-- Quick checks to confirm dataset quality for interview demos.

USE CATALOG healthcare_analytics;
USE SCHEMA provider_referral_graph;

-- Row counts
SELECT 'dim_department' AS table_name, count(*) AS row_count FROM dim_department
UNION ALL
SELECT 'dim_provider', count(*) FROM dim_provider
UNION ALL
SELECT 'dim_patient', count(*) FROM dim_patient
UNION ALL
SELECT 'fact_encounter', count(*) FROM fact_encounter
UNION ALL
SELECT 'fact_referral', count(*) FROM fact_referral;

-- Leakage rate
SELECT
  round(100.0 * avg(CASE WHEN is_leakage THEN 1 ELSE 0 END), 2) AS leakage_pct
FROM fact_referral;

-- Referral hubs
SELECT
  to_provider_id,
  count(*) AS inbound_referrals
FROM fact_referral
GROUP BY to_provider_id
ORDER BY inbound_referrals DESC
LIMIT 10;

-- Loop chain coverage
SELECT
  count(DISTINCT loop_chain_id) AS distinct_loop_chains,
  count(*) AS loop_edges
FROM fact_referral
WHERE is_loop_edge = true;

-- Departments with most leakage
SELECT
  d.department_name AS from_department,
  count(*) AS leakage_referrals
FROM fact_referral r
JOIN dim_department d
  ON r.from_department_id = d.department_id
WHERE r.is_leakage = true
GROUP BY d.department_name
ORDER BY leakage_referrals DESC
LIMIT 10;
