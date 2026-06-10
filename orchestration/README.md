# Orchestration — Apache Airflow (standalone, no Docker)

Airflow's pinned dependencies conflict with `dlt`/`dbt`/`duckdb`, so it is
**not** installed in the project venv. Instead:

- `run_airflow.sh` creates an isolated `.venv-airflow` and installs Airflow
  using the official constraints file for the version + Python.
- The DAG's tasks are `BashOperator`s that `cd` into the project and run the
  `./run.sh` targets (`ingest`, `transform`, `test`), which execute inside the
  project's own uv environment via `uv run`.

This is a clean, realistic separation: the scheduler and the workloads never
share a dependency tree.

## Run

```bash
./run.sh airflow    # or: bash orchestration/run_airflow.sh
```

First run installs Airflow (a few minutes). It then starts `airflow standalone`,
which prints an admin username/password and serves the UI at
http://localhost:8080. Trigger the `renewable_energy_pipeline` DAG from there.

Config (set by the script):

| Var | Value |
|-----|-------|
| `AIRFLOW_HOME` | `orchestration/airflow_home/` (gitignored) |
| `AIRFLOW__CORE__DAGS_FOLDER` | `orchestration/dags/` |
| `AIRFLOW__CORE__LOAD_EXAMPLES` | `False` |
| `ENERGY_PROJECT_DIR` | project root (used by the DAG) |

## DAG

`renewable_energy_pipeline` — `@daily`, `catchup=False`:

```
ingest  ->  transform  ->  test
```
