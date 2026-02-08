"""
Databricks script/notebook: export Unity Catalog graph views to CSV for Neo4j.

Update `export_base_path` before running.
Example:
abfss://<container>@<storage-account>.dfs.core.windows.net/neo4j/provider_referral_graph
"""

from pyspark.sql import DataFrame


# -----------------------------
# Configuration
# -----------------------------
catalog = "healthcare_analytics"
schema = "provider_referral_graph"
export_base_path = "abfss://<container>@<storage-account>.dfs.core.windows.net/neo4j/provider_referral_graph"

# View name -> (output file name, optional sort column)
EXPORTS = {
    "vw_graph_nodes_patient": ("patients.csv", "patient_id"),
    "vw_graph_nodes_provider": ("providers.csv", "provider_id"),
    "vw_graph_nodes_department": ("departments.csv", "department_id"),
    "vw_graph_edges_seen_by": ("seen_by.csv", "edge_id"),
    "vw_graph_edges_refers_to": ("refers_to.csv", "edge_id"),
    "vw_graph_edges_belongs_to": ("belongs_to.csv", "from_provider_id"),
}


def _sort_if_present(df: DataFrame, sort_col: str) -> DataFrame:
    if sort_col and sort_col in df.columns:
        return df.orderBy(sort_col)
    return df


def export_view(view_name: str, output_file: str, sort_col: str) -> None:
    fq_view = f"{catalog}.{schema}.{view_name}"
    tmp_dir = f"{export_base_path}/_tmp/{output_file.replace('.csv', '')}"
    output_path = f"{export_base_path}/{output_file}"

    print(f"Exporting {fq_view} -> {output_path}")

    df = spark.table(fq_view)  # type: ignore[name-defined]
    df = _sort_if_present(df, sort_col)
    row_count = df.count()

    dbutils.fs.rm(tmp_dir, True)  # type: ignore[name-defined]
    (
        df.coalesce(1)
        .write.mode("overwrite")
        .option("header", "true")
        .csv(tmp_dir)
    )

    csv_files = [
        f.path for f in dbutils.fs.ls(tmp_dir)  # type: ignore[name-defined]
        if f.name.startswith("part-") and f.name.endswith(".csv")
    ]
    if not csv_files:
        raise RuntimeError(f"No CSV output generated for {fq_view}")

    dbutils.fs.rm(output_path, True)  # type: ignore[name-defined]
    dbutils.fs.cp(csv_files[0], output_path)  # type: ignore[name-defined]
    dbutils.fs.rm(tmp_dir, True)  # type: ignore[name-defined]

    print(f"Done: {output_file} ({row_count} rows)")


spark.sql(f"USE CATALOG {catalog}")  # type: ignore[name-defined]
spark.sql(f"USE SCHEMA {schema}")  # type: ignore[name-defined]

for view_name, (output_file, sort_col) in EXPORTS.items():
    export_view(view_name, output_file, sort_col)

print("Neo4j CSV export complete.")
