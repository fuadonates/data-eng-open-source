# Renewable Energy — Fully Open-Source Data Engineering Stack

An end-to-end, 100% open-source data pipeline built around renewable-electricity
data — the OSS counterpart to a Microsoft Fabric / OneLake project. Everything
runs **locally under `uv`, no Docker required**.

```
 Our World in Data CSV
          │
        ┌─▼──┐  ingest        ┌────────┐  transform     ┌──────────┐  serve
        │ dlt │ ─────────────▶ │ DuckDB │ ─────────────▶ │  dbt     │ ────────▶  Streamlit
        └────┘  (raw layer)    └────────┘  (staging+marts)└──────────┘
                                    ▲
                                    │  orchestrated by
                                ┌───┴────┐
                                │ Airflow│  (standalone, isolated venv)
                                └────────┘
```

## The stack

| Layer | Tool | Why |
|-------|------|-----|
| Ingestion | [**dlt**](https://dlthub.com) | Declarative pipelines, schema inference, pure-Python |
| Storage / engine | [**DuckDB**](https://duckdb.org) | Zero-config embedded OLAP warehouse (`data/energy.duckdb`) |
| Transformation | [**dbt-duckdb**](https://github.com/duckdb/dbt-duckdb) | Industry-standard SQL modelling + tests |
| Orchestration | [**Apache Airflow**](https://airflow.apache.org) | Standard scheduler, run in standalone mode |
| Quality | dbt tests | `not_null`, `unique`, custom range assertions |
| BI / serving | [**Streamlit**](https://streamlit.io) + [Plotly](https://plotly.com/python/) | Interactive dashboard, no Docker |

**Data:** [Our World in Data — Energy](https://github.com/owid/energy-data)
(public, no API key). One row per country-year, ~130 metrics.

## Quickstart

```bash
./run.sh setup      # uv sync — install the core data stack
./run.sh pipeline   # ingest -> transform -> test  (full run)
./run.sh dashboard  # Streamlit dashboard at localhost:8501
```

Or step by step:

```bash
./run.sh ingest     # dlt: OWID CSV -> DuckDB schema `raw`
./run.sh transform  # dbt: staging views + marts tables
./run.sh test       # dbt data tests
```

## Layout

```
ingestion/        dlt pipeline (energy_pipeline.py)
transform/
  energy_dbt/     dbt project — profiles.yml, models/{staging,marts}, tests/
orchestration/
  dags/           Airflow DAG (renewable_energy_pipeline)
  run_airflow.sh  bootstrap Airflow in an isolated .venv-airflow
dashboard/        Streamlit app
data/             energy.duckdb + raw cache (gitignored)
```

## dbt models

- `stg_energy` (view) — cleaned, typed, renewable-relevant columns since 1985
- `fct_renewable_share` (table) — renewable share + generation mix per country-year
- `mart_country_latest` (table) — latest year per country, ranked by renewable share

## Orchestration

Airflow is kept in a **separate venv** because its dependency constraints
conflict with dlt/dbt. Its tasks shell out to the `./run.sh` targets, which run
in the project venv. See [orchestration/README.md](orchestration/README.md).

> No `make` required — `./run.sh <target>` is the primary entry point. A
> `Makefile` with identical targets is provided for those who have `make`.

```bash
./run.sh airflow    # first run installs Airflow; then opens UI at localhost:8080
```

## How this maps to Microsoft Fabric

| This project | Microsoft Fabric equivalent |
|--------------|-----------------------------|
| dlt | Data Factory pipelines / Dataflows |
| DuckDB + dbt marts | OneLake Lakehouse + notebooks/SQL |
| dbt tests | Data quality / Purview |
| Airflow | Fabric pipeline orchestration |
| Streamlit | Power BI |
