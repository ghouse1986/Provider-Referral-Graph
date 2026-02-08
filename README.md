# Patient Referral Network Analysis (Provider Domain)

End-to-end interview project for healthcare referral analytics using:
- Databricks + Unity Catalog for curated relationship data
- Neo4j for graph traversal and network analytics
- Power BI / Fabric for KPI reporting

## Business Problem

Large health systems struggle to analyze provider referral behavior:
- multi-hop chains (`PCP -> Specialist -> Subspecialist -> Imaging -> PCP`)
- leakage to out-of-network providers
- referral bottlenecks and high-centrality hubs
- unnecessary referral loops

## Project Status

Phase 1 is complete and Phase 2 scaffolding is added:
- Unity Catalog table model
- Synthetic seed data with realistic referral behavior
- Graph export views for Neo4j ingestion
- Validation queries for leakage/hub/loop analysis
- Databricks CSV export script for Neo4j
- Neo4j constraints, load script, and analytics query pack

## Repository Layout

- `sql/01_uc_schema_and_tables.sql`: creates UC catalog, schema, and Delta tables
- `sql/02_seed_synthetic_data.sql`: populates dimensions/facts with synthetic healthcare data
- `sql/03_graph_export_views.sql`: creates graph-shaped views for node/edge export
- `sql/04_validation_queries.sql`: sanity checks and demo-ready KPIs
- `databricks/neo4j_export_graph_csv.py`: exports graph views to Neo4j-ready CSVs
- `neo4j/cypher/01_constraints.cypher`: graph constraints
- `neo4j/cypher/02_load_from_csv.cypher`: Neo4j loader
- `neo4j/cypher/03_analytics_queries.cypher`: graph analytics queries
- `docs/GITHUB_SETUP.md`: commands to publish this to GitHub

## Quick Start (Databricks)

Run scripts in this order:

1. `sql/01_uc_schema_and_tables.sql`
2. `sql/02_seed_synthetic_data.sql`
3. `sql/03_graph_export_views.sql`
4. `sql/04_validation_queries.sql`

## Expected Data Volumes

- `dim_department`: 12
- `dim_provider`: 400
- `dim_patient`: 10,000
- `fact_encounter`: 80,000
- `fact_referral`: ~25k to ~30k

## Interview Narrative

Use this architecture story:

1. Raw EHR data lands in ADLS.
2. Databricks transforms data to curated provider/patient/encounter/referral tables in Unity Catalog.
3. Curated relationships are exported to Neo4j using `vw_graph_*` views.
4. Cypher graph queries detect loops, hub providers, and leakage paths.
5. KPIs are published to Power BI / Microsoft Fabric.

## Next Build Steps

- BI metric layer and dashboard specs
- Orchestration (Databricks Workflows / Fabric pipelines)
