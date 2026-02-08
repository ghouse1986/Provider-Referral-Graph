// Load script for Neo4j Browser.
// 1) Set baseUrl to where CSV files are hosted and readable by Neo4j.
// 2) Run each section in order.

:param baseUrl => 'https://<storage-or-web-endpoint>/provider_referral_graph';

// -----------------------------
// Nodes
// -----------------------------

LOAD CSV WITH HEADERS FROM $baseUrl + '/patients.csv' AS row
WITH row
WHERE row.patient_id IS NOT NULL AND trim(row.patient_id) <> ''
MERGE (p:Patient {patient_id: row.patient_id})
SET
  p.mrn = row.mrn,
  p.birth_date = CASE
    WHEN row.birth_date IS NULL OR trim(row.birth_date) = '' THEN NULL
    ELSE date(row.birth_date)
  END,
  p.sex = row.sex,
  p.zip_code = row.zip_code,
  p.risk_score = CASE
    WHEN row.risk_score IS NULL OR trim(row.risk_score) = '' THEN NULL
    ELSE toFloat(row.risk_score)
  END;

LOAD CSV WITH HEADERS FROM $baseUrl + '/providers.csv' AS row
WITH row
WHERE row.provider_id IS NOT NULL AND trim(row.provider_id) <> ''
MERGE (p:Provider {provider_id: row.provider_id})
SET
  p.npi = row.npi,
  p.provider_name = row.provider_name,
  p.provider_role = row.provider_role,
  p.specialty = row.specialty,
  p.department_id = row.department_id,
  p.network_status = row.network_status;

LOAD CSV WITH HEADERS FROM $baseUrl + '/departments.csv' AS row
WITH row
WHERE row.department_id IS NOT NULL AND trim(row.department_id) <> ''
MERGE (d:Department {department_id: row.department_id})
SET
  d.department_name = row.department_name,
  d.service_line = row.service_line,
  d.campus = row.campus;

// -----------------------------
// Edges
// -----------------------------

LOAD CSV WITH HEADERS FROM $baseUrl + '/belongs_to.csv' AS row
WITH row
WHERE row.from_provider_id IS NOT NULL
  AND trim(row.from_provider_id) <> ''
  AND row.to_department_id IS NOT NULL
  AND trim(row.to_department_id) <> ''
MATCH (p:Provider {provider_id: row.from_provider_id})
MATCH (d:Department {department_id: row.to_department_id})
MERGE (p)-[:BELONGS_TO]->(d);

LOAD CSV WITH HEADERS FROM $baseUrl + '/seen_by.csv' AS row
WITH row
WHERE row.edge_id IS NOT NULL
  AND trim(row.edge_id) <> ''
  AND row.from_patient_id IS NOT NULL
  AND trim(row.from_patient_id) <> ''
  AND row.to_provider_id IS NOT NULL
  AND trim(row.to_provider_id) <> ''
MATCH (pa:Patient {patient_id: row.from_patient_id})
MATCH (pr:Provider {provider_id: row.to_provider_id})
MERGE (pa)-[r:SEEN_BY {encounter_id: row.edge_id}]->(pr)
SET
  r.encounter_type = row.encounter_type,
  r.encounter_ts = CASE
    WHEN row.encounter_ts IS NULL OR trim(row.encounter_ts) = '' THEN NULL
    ELSE datetime(replace(row.encounter_ts, ' ', 'T'))
  END,
  r.diagnosis_code = row.diagnosis_code,
  r.cpt_code = row.cpt_code;

LOAD CSV WITH HEADERS FROM $baseUrl + '/refers_to.csv' AS row
WITH row
WHERE row.edge_id IS NOT NULL
  AND trim(row.edge_id) <> ''
  AND row.from_provider_id IS NOT NULL
  AND trim(row.from_provider_id) <> ''
  AND row.to_provider_id IS NOT NULL
  AND trim(row.to_provider_id) <> ''
MATCH (fromP:Provider {provider_id: row.from_provider_id})
MATCH (toP:Provider {provider_id: row.to_provider_id})
MERGE (fromP)-[r:REFERS_TO {referral_id: row.edge_id}]->(toP)
SET
  r.patient_id = row.patient_id,
  r.referral_ts = CASE
    WHEN row.referral_ts IS NULL OR trim(row.referral_ts) = '' THEN NULL
    ELSE datetime(replace(row.referral_ts, ' ', 'T'))
  END,
  r.reason_code = row.reason_code,
  r.priority = row.priority,
  r.status = row.status,
  r.target_network_status = row.target_network_status,
  r.is_leakage = CASE
    WHEN row.is_leakage = 'true' THEN true
    ELSE false
  END,
  r.is_loop_edge = CASE
    WHEN row.is_loop_edge = 'true' THEN true
    ELSE false
  END,
  r.loop_chain_id = row.loop_chain_id,
  r.synthetic_pattern = row.synthetic_pattern;
