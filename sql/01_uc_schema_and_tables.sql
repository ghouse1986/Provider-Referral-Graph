-- Phase 1: Unity Catalog objects for provider referral network analysis.
-- Run this in a Databricks SQL warehouse or notebook.

CREATE CATALOG IF NOT EXISTS healthcare_analytics;
USE CATALOG healthcare_analytics;

CREATE SCHEMA IF NOT EXISTS provider_referral_graph;
USE SCHEMA provider_referral_graph;

CREATE TABLE IF NOT EXISTS dim_department (
  department_id INT,
  department_name STRING,
  service_line STRING,
  campus STRING
)
USING DELTA;

CREATE TABLE IF NOT EXISTS dim_provider (
  provider_id BIGINT,
  npi STRING,
  provider_name STRING,
  provider_role STRING,      -- PCP | SPECIALIST | SUBSPECIALIST | IMAGING
  specialty STRING,
  department_id INT,
  network_status STRING,     -- IN_NETWORK | OUT_OF_NETWORK
  provider_status STRING     -- ACTIVE | INACTIVE
)
USING DELTA;

CREATE TABLE IF NOT EXISTS dim_patient (
  patient_id BIGINT,
  mrn STRING,
  birth_date DATE,
  sex STRING,
  zip_code STRING,
  risk_score DECIMAL(5, 2)
)
USING DELTA;

CREATE TABLE IF NOT EXISTS fact_encounter (
  encounter_id BIGINT,
  patient_id BIGINT,
  provider_id BIGINT,
  department_id INT,
  encounter_type STRING,
  encounter_ts TIMESTAMP,
  diagnosis_code STRING,
  cpt_code STRING
)
USING DELTA;

CREATE TABLE IF NOT EXISTS fact_referral (
  referral_id BIGINT,
  patient_id BIGINT,
  source_encounter_id BIGINT,
  from_provider_id BIGINT,
  to_provider_id BIGINT,
  from_department_id INT,
  to_department_id INT,
  referral_ts TIMESTAMP,
  reason_code STRING,
  priority STRING,
  status STRING,
  target_network_status STRING,
  is_leakage BOOLEAN,
  is_loop_edge BOOLEAN,
  loop_chain_id STRING,
  synthetic_pattern STRING
)
USING DELTA;
