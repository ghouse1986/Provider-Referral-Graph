-- Graph-shaped views for Neo4j export (nodes and relationships).

USE CATALOG healthcare_analytics;
USE SCHEMA provider_referral_graph;

CREATE OR REPLACE VIEW vw_graph_nodes_patient AS
SELECT
  CAST(patient_id AS STRING) AS patient_id,
  mrn,
  birth_date,
  sex,
  zip_code,
  risk_score
FROM dim_patient;

CREATE OR REPLACE VIEW vw_graph_nodes_provider AS
SELECT
  CAST(provider_id AS STRING) AS provider_id,
  npi,
  provider_name,
  provider_role,
  specialty,
  CAST(department_id AS STRING) AS department_id,
  network_status
FROM dim_provider;

CREATE OR REPLACE VIEW vw_graph_nodes_department AS
SELECT
  CAST(department_id AS STRING) AS department_id,
  department_name,
  service_line,
  campus
FROM dim_department;

CREATE OR REPLACE VIEW vw_graph_edges_seen_by AS
SELECT
  CAST(encounter_id AS STRING) AS edge_id,
  CAST(patient_id AS STRING) AS from_patient_id,
  CAST(provider_id AS STRING) AS to_provider_id,
  encounter_ts,
  encounter_type,
  diagnosis_code,
  cpt_code
FROM fact_encounter;

CREATE OR REPLACE VIEW vw_graph_edges_refers_to AS
SELECT
  CAST(referral_id AS STRING) AS edge_id,
  CAST(patient_id AS STRING) AS patient_id,
  CAST(from_provider_id AS STRING) AS from_provider_id,
  CAST(to_provider_id AS STRING) AS to_provider_id,
  referral_ts,
  reason_code,
  priority,
  status,
  target_network_status,
  is_leakage,
  is_loop_edge,
  loop_chain_id,
  synthetic_pattern
FROM fact_referral;

CREATE OR REPLACE VIEW vw_graph_edges_belongs_to AS
SELECT
  CAST(provider_id AS STRING) AS from_provider_id,
  CAST(department_id AS STRING) AS to_department_id
FROM dim_provider;
