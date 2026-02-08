-- Phase 1 seed data for Unity Catalog tables.
-- Idempotent: uses INSERT OVERWRITE.

USE CATALOG healthcare_analytics;
USE SCHEMA provider_referral_graph;

-- Departments
INSERT OVERWRITE dim_department
SELECT *
FROM VALUES
  (1,  'Family Medicine',      'Primary Care', 'North Campus'),
  (2,  'Internal Medicine',    'Primary Care', 'Central Campus'),
  (3,  'Pediatrics',           'Primary Care', 'South Campus'),
  (4,  'Cardiology',           'Specialty',    'Central Campus'),
  (5,  'Orthopedics',          'Specialty',    'North Campus'),
  (6,  'Neurology',            'Specialty',    'Central Campus'),
  (7,  'Endocrinology',        'Subspecialty', 'South Campus'),
  (8,  'Oncology',             'Subspecialty', 'Central Campus'),
  (9,  'Nephrology',           'Subspecialty', 'North Campus'),
  (10, 'Diagnostic Imaging',   'Diagnostics',  'Central Campus'),
  (11, 'Gastroenterology',     'Subspecialty', 'South Campus'),
  (12, 'Pulmonology',          'Specialty',    'North Campus')
AS t(department_id, department_name, service_line, campus);

-- Providers
INSERT OVERWRITE dim_provider
WITH base AS (
  SELECT id + 1 AS provider_id
  FROM range(400)
)
SELECT
  b.provider_id,
  lpad(CAST(1000000000 + b.provider_id AS STRING), 10, '0') AS npi,
  concat('Provider_', lpad(CAST(b.provider_id AS STRING), 4, '0')) AS provider_name,
  CASE
    WHEN dept_id IN (1, 2, 3) THEN 'PCP'
    WHEN dept_id IN (10) THEN 'IMAGING'
    WHEN dept_id IN (7, 8, 9, 11) THEN 'SUBSPECIALIST'
    ELSE 'SPECIALIST'
  END AS provider_role,
  CASE dept_id
    WHEN 1 THEN 'FAMILY_MEDICINE'
    WHEN 2 THEN 'INTERNAL_MEDICINE'
    WHEN 3 THEN 'PEDIATRICS'
    WHEN 4 THEN 'CARDIOLOGY'
    WHEN 5 THEN 'ORTHOPEDICS'
    WHEN 6 THEN 'NEUROLOGY'
    WHEN 7 THEN 'ENDOCRINOLOGY'
    WHEN 8 THEN 'ONCOLOGY'
    WHEN 9 THEN 'NEPHROLOGY'
    WHEN 10 THEN 'RADIOLOGY'
    WHEN 11 THEN 'GASTROENTEROLOGY'
    ELSE 'PULMONOLOGY'
  END AS specialty,
  dept_id AS department_id,
  CASE
    WHEN pmod(xxhash64(CAST(b.provider_id AS STRING)), 100) < 85 THEN 'IN_NETWORK'
    ELSE 'OUT_OF_NETWORK'
  END AS network_status,
  CASE
    WHEN pmod(xxhash64(concat('status_', CAST(b.provider_id AS STRING))), 100) < 97 THEN 'ACTIVE'
    ELSE 'INACTIVE'
  END AS provider_status
FROM (
  SELECT provider_id, CAST(((provider_id - 1) % 12) + 1 AS INT) AS dept_id
  FROM base
) b;

-- Patients
INSERT OVERWRITE dim_patient
SELECT
  id + 1 AS patient_id,
  concat('MRN', lpad(CAST(id + 1 AS STRING), 8, '0')) AS mrn,
  date_sub(
    current_date(),
    CAST(
      (18 + pmod(xxhash64(concat('age_', CAST(id AS STRING))), 72)) * 365
      + pmod(xxhash64(concat('offset_', CAST(id AS STRING))), 364)
      AS INT
    )
  ) AS birth_date,
  element_at(array('F', 'M', 'U'), pmod(xxhash64(concat('sex_', CAST(id AS STRING))), 3) + 1) AS sex,
  lpad(CAST(10000 + pmod(xxhash64(concat('zip_', CAST(id AS STRING))), 89999) AS STRING), 5, '0') AS zip_code,
  CAST(round(pmod(xxhash64(concat('risk_', CAST(id AS STRING))), 1000) / 100.0, 2) AS DECIMAL(5, 2)) AS risk_score
FROM range(10000);

-- Encounters
INSERT OVERWRITE fact_encounter
WITH raw_encounters AS (
  SELECT
    id + 1 AS encounter_id,
    pmod(xxhash64(concat('patient_', CAST(id AS STRING))), 10000) + 1 AS patient_id,
    pmod(xxhash64(concat('provider_', CAST(id AS STRING))), 400) + 1 AS provider_id,
    element_at(
      array('OFFICE_VISIT', 'FOLLOW_UP', 'TELEHEALTH', 'ED_VISIT'),
      pmod(xxhash64(concat('etype_', CAST(id AS STRING))), 4) + 1
    ) AS encounter_type,
    to_timestamp(
      from_unixtime(
        unix_timestamp(current_timestamp())
        - pmod(xxhash64(concat('ets_', CAST(id AS STRING))), 365) * 86400
      )
    ) AS encounter_ts
  FROM range(80000)
)
SELECT
  r.encounter_id,
  r.patient_id,
  r.provider_id,
  p.department_id,
  r.encounter_type,
  r.encounter_ts,
  element_at(
    array('E11.9', 'I10', 'M54.5', 'R51', 'J45.909', 'N18.9', 'K21.9'),
    pmod(xxhash64(concat('dx_', CAST(r.encounter_id AS STRING))), 7) + 1
  ) AS diagnosis_code,
  element_at(
    array('99213', '99214', '93000', '70553', '73721', '71046', '80053'),
    pmod(xxhash64(concat('cpt_', CAST(r.encounter_id AS STRING))), 7) + 1
  ) AS cpt_code
FROM raw_encounters r
JOIN dim_provider p
  ON r.provider_id = p.provider_id;

-- Referrals (base + explicit loop chains)
INSERT OVERWRITE fact_referral
WITH role_pool AS (
  SELECT
    provider_role,
    provider_id,
    department_id,
    network_status,
    row_number() OVER (PARTITION BY provider_role ORDER BY provider_id) AS rn,
    count(*) OVER (PARTITION BY provider_role) AS cnt
  FROM dim_provider
  WHERE provider_status = 'ACTIVE'
),
candidate_referrals AS (
  SELECT
    e.encounter_id AS source_encounter_id,
    e.patient_id,
    e.provider_id AS from_provider_id,
    e.department_id AS from_department_id,
    e.encounter_ts,
    p.provider_role AS from_role,
    row_number() OVER (ORDER BY e.encounter_id) AS seq_id
  FROM fact_encounter e
  JOIN dim_provider p
    ON e.provider_id = p.provider_id
  WHERE pmod(xxhash64(concat('ref_', CAST(e.encounter_id AS STRING))), 100) < 32
),
base_referrals AS (
  SELECT
    c.patient_id,
    c.source_encounter_id,
    c.from_provider_id,
    tp.provider_id AS to_provider_id,
    c.from_department_id,
    tp.department_id AS to_department_id,
    to_timestamp(
      from_unixtime(
        unix_timestamp(c.encounter_ts)
        + pmod(xxhash64(concat('lag_', CAST(c.seq_id AS STRING))), 5) * 86400
      )
    ) AS referral_ts,
    element_at(
      array('CHRONIC_CARE', 'ABNORMAL_LAB', 'IMAGING_REVIEW', 'POST_ED', 'SECOND_OPINION'),
      pmod(xxhash64(concat('reason_', CAST(c.seq_id AS STRING))), 5) + 1
    ) AS reason_code,
    element_at(
      array('ROUTINE', 'URGENT', 'STAT'),
      pmod(xxhash64(concat('priority_', CAST(c.seq_id AS STRING))), 3) + 1
    ) AS priority,
    element_at(
      array('COMPLETED', 'SCHEDULED', 'PENDING', 'CANCELLED'),
      pmod(xxhash64(concat('status_', CAST(c.seq_id AS STRING))), 4) + 1
    ) AS status,
    tp.network_status AS target_network_status,
    tp.network_status = 'OUT_OF_NETWORK' AS is_leakage,
    false AS is_loop_edge,
    CAST(NULL AS STRING) AS loop_chain_id,
    'BASE_FLOW' AS synthetic_pattern,
    CAST(c.seq_id AS BIGINT) AS sort_key
  FROM candidate_referrals c
  JOIN role_pool tp
    ON tp.provider_role = CASE c.from_role
      WHEN 'PCP' THEN 'SPECIALIST'
      WHEN 'SPECIALIST' THEN 'SUBSPECIALIST'
      WHEN 'SUBSPECIALIST' THEN 'IMAGING'
      WHEN 'IMAGING' THEN 'PCP'
      ELSE 'SPECIALIST'
    END
   AND tp.rn = pmod(xxhash64(concat('target_', CAST(c.seq_id AS STRING))), tp.cnt) + 1
),
loop_patients AS (
  SELECT
    patient_id,
    row_number() OVER (ORDER BY patient_id) AS loop_num,
    to_timestamp(
      from_unixtime(
        unix_timestamp(current_timestamp())
        - pmod(xxhash64(concat('loop_ts_', CAST(patient_id AS STRING))), 120) * 86400
      )
    ) AS loop_start_ts
  FROM dim_patient
  WHERE pmod(xxhash64(concat('loop_', CAST(patient_id AS STRING))), 100) < 4
),
pcp_pool AS (
  SELECT provider_id, department_id, network_status, rn, cnt
  FROM role_pool
  WHERE provider_role = 'PCP'
),
spec_pool AS (
  SELECT provider_id, department_id, network_status, rn, cnt
  FROM role_pool
  WHERE provider_role = 'SPECIALIST'
),
sub_pool AS (
  SELECT provider_id, department_id, network_status, rn, cnt
  FROM role_pool
  WHERE provider_role = 'SUBSPECIALIST'
),
img_pool AS (
  SELECT provider_id, department_id, network_status, rn, cnt
  FROM role_pool
  WHERE provider_role = 'IMAGING'
),
loop_assignments AS (
  SELECT
    lp.patient_id,
    lp.loop_num,
    lp.loop_start_ts,
    pcp.provider_id AS pcp_id,
    pcp.department_id AS pcp_dept,
    pcp.network_status AS pcp_network,
    spec.provider_id AS spec_id,
    spec.department_id AS spec_dept,
    spec.network_status AS spec_network,
    sub.provider_id AS sub_id,
    sub.department_id AS sub_dept,
    sub.network_status AS sub_network,
    img.provider_id AS img_id,
    img.department_id AS img_dept,
    img.network_status AS img_network
  FROM loop_patients lp
  JOIN pcp_pool pcp
    ON pcp.rn = pmod(xxhash64(concat('pcp_', CAST(lp.patient_id AS STRING))), pcp.cnt) + 1
  JOIN spec_pool spec
    ON spec.rn = pmod(xxhash64(concat('spec_', CAST(lp.patient_id AS STRING))), spec.cnt) + 1
  JOIN sub_pool sub
    ON sub.rn = pmod(xxhash64(concat('sub_', CAST(lp.patient_id AS STRING))), sub.cnt) + 1
  JOIN img_pool img
    ON img.rn = pmod(xxhash64(concat('img_', CAST(lp.patient_id AS STRING))), img.cnt) + 1
),
loop_referrals AS (
  SELECT
    patient_id,
    CAST(NULL AS BIGINT) AS source_encounter_id,
    pcp_id AS from_provider_id,
    spec_id AS to_provider_id,
    pcp_dept AS from_department_id,
    spec_dept AS to_department_id,
    loop_start_ts AS referral_ts,
    'CHRONIC_CARE' AS reason_code,
    'ROUTINE' AS priority,
    'COMPLETED' AS status,
    spec_network AS target_network_status,
    spec_network = 'OUT_OF_NETWORK' AS is_leakage,
    true AS is_loop_edge,
    concat('LOOP_', lpad(CAST(loop_num AS STRING), 6, '0')) AS loop_chain_id,
    'PCP_SPECIALIST_SUBSPECIALIST_IMAGING_PCP' AS synthetic_pattern,
    CAST(900000000 + loop_num * 10 + 1 AS BIGINT) AS sort_key
  FROM loop_assignments

  UNION ALL

  SELECT
    patient_id,
    CAST(NULL AS BIGINT) AS source_encounter_id,
    spec_id AS from_provider_id,
    sub_id AS to_provider_id,
    spec_dept AS from_department_id,
    sub_dept AS to_department_id,
    to_timestamp(from_unixtime(unix_timestamp(loop_start_ts) + 86400)) AS referral_ts,
    'ABNORMAL_LAB' AS reason_code,
    'ROUTINE' AS priority,
    'COMPLETED' AS status,
    sub_network AS target_network_status,
    sub_network = 'OUT_OF_NETWORK' AS is_leakage,
    true AS is_loop_edge,
    concat('LOOP_', lpad(CAST(loop_num AS STRING), 6, '0')) AS loop_chain_id,
    'PCP_SPECIALIST_SUBSPECIALIST_IMAGING_PCP' AS synthetic_pattern,
    CAST(900000000 + loop_num * 10 + 2 AS BIGINT) AS sort_key
  FROM loop_assignments

  UNION ALL

  SELECT
    patient_id,
    CAST(NULL AS BIGINT) AS source_encounter_id,
    sub_id AS from_provider_id,
    img_id AS to_provider_id,
    sub_dept AS from_department_id,
    img_dept AS to_department_id,
    to_timestamp(from_unixtime(unix_timestamp(loop_start_ts) + 172800)) AS referral_ts,
    'IMAGING_REVIEW' AS reason_code,
    'URGENT' AS priority,
    'COMPLETED' AS status,
    img_network AS target_network_status,
    img_network = 'OUT_OF_NETWORK' AS is_leakage,
    true AS is_loop_edge,
    concat('LOOP_', lpad(CAST(loop_num AS STRING), 6, '0')) AS loop_chain_id,
    'PCP_SPECIALIST_SUBSPECIALIST_IMAGING_PCP' AS synthetic_pattern,
    CAST(900000000 + loop_num * 10 + 3 AS BIGINT) AS sort_key
  FROM loop_assignments

  UNION ALL

  SELECT
    patient_id,
    CAST(NULL AS BIGINT) AS source_encounter_id,
    img_id AS from_provider_id,
    pcp_id AS to_provider_id,
    img_dept AS from_department_id,
    pcp_dept AS to_department_id,
    to_timestamp(from_unixtime(unix_timestamp(loop_start_ts) + 259200)) AS referral_ts,
    'RESULTS_REVIEW' AS reason_code,
    'ROUTINE' AS priority,
    'COMPLETED' AS status,
    pcp_network AS target_network_status,
    pcp_network = 'OUT_OF_NETWORK' AS is_leakage,
    true AS is_loop_edge,
    concat('LOOP_', lpad(CAST(loop_num AS STRING), 6, '0')) AS loop_chain_id,
    'PCP_SPECIALIST_SUBSPECIALIST_IMAGING_PCP' AS synthetic_pattern,
    CAST(900000000 + loop_num * 10 + 4 AS BIGINT) AS sort_key
  FROM loop_assignments
),
all_referrals AS (
  SELECT
    patient_id,
    source_encounter_id,
    from_provider_id,
    to_provider_id,
    from_department_id,
    to_department_id,
    referral_ts,
    reason_code,
    priority,
    status,
    target_network_status,
    is_leakage,
    is_loop_edge,
    loop_chain_id,
    synthetic_pattern,
    sort_key
  FROM base_referrals

  UNION ALL

  SELECT
    patient_id,
    source_encounter_id,
    from_provider_id,
    to_provider_id,
    from_department_id,
    to_department_id,
    referral_ts,
    reason_code,
    priority,
    status,
    target_network_status,
    is_leakage,
    is_loop_edge,
    loop_chain_id,
    synthetic_pattern,
    sort_key
  FROM loop_referrals
)
SELECT
  CAST(row_number() OVER (ORDER BY sort_key) AS BIGINT) AS referral_id,
  patient_id,
  source_encounter_id,
  from_provider_id,
  to_provider_id,
  from_department_id,
  to_department_id,
  referral_ts,
  reason_code,
  priority,
  status,
  target_network_status,
  is_leakage,
  is_loop_edge,
  loop_chain_id,
  synthetic_pattern
FROM all_referrals;
