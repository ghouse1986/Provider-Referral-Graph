# Neo4j Layer (Phase 2)

This folder contains scripts to move curated Databricks relationship data into Neo4j and run graph analytics.

## Files

- `cypher/01_constraints.cypher`: unique constraints for graph node keys
- `cypher/02_load_from_csv.cypher`: node/edge load from CSV files
- `cypher/03_analytics_queries.cypher`: interview-ready analytics queries
- `../databricks/neo4j_export_graph_csv.py`: Databricks export script for CSV generation

## Run Sequence

1. In Databricks, run `databricks/neo4j_export_graph_csv.py` after updating `export_base_path`.
2. Host the generated CSV files where Neo4j can read them (HTTP(S) URL or Neo4j import directory).
3. In Neo4j Browser:
   - run `cypher/01_constraints.cypher`
   - run `cypher/02_load_from_csv.cypher` (set `baseUrl` first)
   - run `cypher/03_analytics_queries.cypher`

## CSV Files Expected By Loader

- `patients.csv`
- `providers.csv`
- `departments.csv`
- `seen_by.csv`
- `refers_to.csv`
- `belongs_to.csv`

## Labels and Relationships

- Labels: `Patient`, `Provider`, `Department`
- Relationships:
  - `(:Patient)-[:SEEN_BY]->(:Provider)`
  - `(:Provider)-[:REFERS_TO]->(:Provider)`
  - `(:Provider)-[:BELONGS_TO]->(:Department)`
