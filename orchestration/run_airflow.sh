#!/usr/bin/env bash
# Bootstrap Apache Airflow in standalone mode in an ISOLATED uv venv.
#
# Airflow's constraints pin huge swaths of the dependency tree and conflict
# with dlt/dbt/duckdb, so we never put it in the project venv. Instead it lives
# in .venv-airflow and its tasks shell out to the project's ./run.sh targets.
#
# Metadata backend: if orchestration/airflow.env exists it is sourced to point
# Airflow at PostgreSQL + LocalExecutor (production-grade, no SQLite/Sequential
# warnings). Without it, Airflow falls back to zero-setup SQLite standalone.
#
# Usage:  bash orchestration/run_airflow.sh
# Then open http://localhost:8080 (the standalone command prints admin creds).
set -euo pipefail

PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$PROJECT_DIR"

AIRFLOW_VERSION="2.10.4"
PY_VERSION="3.12"
CONSTRAINTS="https://raw.githubusercontent.com/apache/airflow/constraints-${AIRFLOW_VERSION}/constraints-${PY_VERSION}.txt"

export AIRFLOW_HOME="$PROJECT_DIR/orchestration/airflow_home"
export ENERGY_PROJECT_DIR="$PROJECT_DIR"
export AIRFLOW__CORE__DAGS_FOLDER="$PROJECT_DIR/orchestration/dags"
export AIRFLOW__CORE__LOAD_EXAMPLES="False"

if [ ! -d "$PROJECT_DIR/.venv-airflow" ]; then
  echo ">> Creating isolated Airflow venv (.venv-airflow, Python ${PY_VERSION})"
  uv venv --python "$PY_VERSION" "$PROJECT_DIR/.venv-airflow"
  echo ">> Installing Apache Airflow ${AIRFLOW_VERSION} [postgres] with official constraints"
  VIRTUAL_ENV="$PROJECT_DIR/.venv-airflow" uv pip install \
    "apache-airflow[postgres]==${AIRFLOW_VERSION}" --constraint "$CONSTRAINTS"
fi

# Source the Postgres/LocalExecutor config if present (else stay on SQLite dev).
if [ -f "$PROJECT_DIR/orchestration/airflow.env" ]; then
  # shellcheck disable=SC1091
  source "$PROJECT_DIR/orchestration/airflow.env"
  echo ">> Backend: PostgreSQL + ${AIRFLOW__CORE__EXECUTOR}"
else
  echo ">> Backend: SQLite + SequentialExecutor (dev; create orchestration/airflow.env for Postgres)"
fi

# `airflow standalone` spawns its webserver/scheduler/triggerer by invoking the
# bare command `airflow`, so the venv's bin MUST be on PATH (not just called by
# absolute path) or those child processes fail with FileNotFoundError.
export PATH="$PROJECT_DIR/.venv-airflow/bin:$PATH"

echo ">> AIRFLOW_HOME=$AIRFLOW_HOME"
echo ">> DAGs from $AIRFLOW__CORE__DAGS_FOLDER"
echo ">> Starting 'airflow standalone' — UI at http://localhost:8080"
exec airflow standalone
