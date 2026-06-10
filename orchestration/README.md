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

## Metadata backend: PostgreSQL + LocalExecutor

Airflow's `standalone` defaults (SQLite + SequentialExecutor) trigger the
"not for production" warnings and allow no task parallelism. This project uses
a **PostgreSQL** metadata DB and **LocalExecutor** instead.

`run_airflow.sh` sources `orchestration/airflow.env` (gitignored) if present:

```bash
export AIRFLOW__DATABASE__SQL_ALCHEMY_CONN="postgresql+psycopg2://airflow:***@localhost:5432/airflow"
export AIRFLOW__CORE__EXECUTOR="LocalExecutor"
```

If that file is absent, it falls back to zero-setup SQLite dev mode. Copy
`airflow.env.example` → `airflow.env` and fill in the password to enable Postgres.

One-time Postgres provisioning (system install, needs sudo):

```bash
sudo apt install -y postgresql && sudo systemctl enable --now postgresql
sudo -u postgres psql -v ON_ERROR_STOP=1 <<'SQL'
CREATE ROLE airflow LOGIN PASSWORD '<password from airflow.env>';
CREATE DATABASE airflow OWNER airflow;
\connect airflow
GRANT ALL ON SCHEMA public TO airflow;
ALTER SCHEMA public OWNER TO airflow;
SQL
```

The driver (`apache-airflow[postgres]`/`psycopg2`) is installed into `.venv-airflow`
automatically by `run_airflow.sh`.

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
