#!/usr/bin/env bash
# make-free task runner. Usage: ./run.sh <target>
#   setup | ingest | transform | test | pipeline | dashboard | airflow | clean
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$ROOT"
DBT_DIR="transform/energy_dbt"

setup()     { uv sync; }
ingest()    { uv run python ingestion/energy_pipeline.py; }
transform() { ( cd "$DBT_DIR" && DBT_PROFILES_DIR=. uv run dbt run ); }
test()      { ( cd "$DBT_DIR" && DBT_PROFILES_DIR=. uv run dbt test ); }
pipeline()  { ingest && transform && test; }
dashboard() { uv run streamlit run dashboard/app.py; }
airflow()   { bash orchestration/run_airflow.sh; }
clean() {
  rm -f data/energy.duckdb data/energy.duckdb.wal
  rm -rf "$DBT_DIR/target" "$DBT_DIR/dbt_packages" "$DBT_DIR/logs"
}

target="${1:-help}"
case "$target" in
  setup|ingest|transform|test|pipeline|dashboard|airflow|clean) "$target" ;;
  *) echo "Usage: ./run.sh {setup|ingest|transform|test|pipeline|dashboard|airflow|clean}"; exit 1 ;;
esac
