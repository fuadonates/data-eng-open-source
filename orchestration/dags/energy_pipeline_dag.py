"""Airflow DAG orchestrating the renewable-energy pipeline.

Each task shells out to the project's `make` targets, which run inside the
project's own uv environment. This keeps Airflow's heavy dependency pins
(installed in .venv-airflow) fully isolated from dlt / dbt / duckdb.

    ingest  ->  transform  ->  test
"""

from __future__ import annotations

import os
from datetime import datetime, timedelta

from airflow import DAG
from airflow.operators.bash import BashOperator

# PROJECT_DIR is exported by run_airflow.sh; fall back to a sensible default.
PROJECT_DIR = os.environ.get(
    "ENERGY_PROJECT_DIR",
    os.path.expanduser("~/projects/project-data-eng-open.source"),
)

default_args = {
    "owner": "data-eng",
    "retries": 1,
    "retry_delay": timedelta(minutes=2),
}


def _make(target: str) -> str:
    # Use bash login so uv/PATH resolve the same way as an interactive shell.
    return f"cd {PROJECT_DIR} && make {target}"


with DAG(
    dag_id="renewable_energy_pipeline",
    description="dlt -> DuckDB -> dbt for OWID renewable-energy data",
    default_args=default_args,
    schedule="@daily",
    start_date=datetime(2024, 1, 1),
    catchup=False,
    tags=["energy", "dlt", "dbt", "duckdb"],
) as dag:
    ingest = BashOperator(task_id="ingest", bash_command=_make("ingest"))
    transform = BashOperator(task_id="transform", bash_command=_make("transform"))
    test = BashOperator(task_id="test", bash_command=_make("test"))

    ingest >> transform >> test
