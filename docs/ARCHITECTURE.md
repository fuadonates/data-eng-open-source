# Architecture & Design Brief — Renewable-Energy Open-Source Data Stack

> **Purpose of this document:** a self-contained brief to hand to a design /
> diagramming tool (e.g. Claude in design mode) to produce a clean **schematic
> of the whole process**. It describes every component, the data flow between
> them, the technologies, and the layers — plus ready-to-render Mermaid
> diagrams. A good schematic should show the five pipeline stages left-to-right,
> the medallion layers inside the warehouse, and Airflow orchestrating the flow.

---

## 1. One-line summary
A fully open-source, Docker-free pipeline that ingests global renewable-electricity
data, models it into analytics-ready tables, orchestrates the refresh on a
schedule, and serves it in an interactive dashboard.

## 2. Components (the boxes in the schematic)

| # | Component | Technology | Role | Artifact |
|---|-----------|-----------|------|----------|
| 1 | **Source** | Our World in Data CSV (HTTP) | External raw data, ~17k country-year rows | `owid-energy-data.csv` |
| 2 | **Ingestion** | dlt (Python) | Download, infer schema, load to warehouse | `ingestion/energy_pipeline.py` |
| 3 | **Lakehouse / Warehouse** | DuckDB (embedded OLAP) | Single-file analytical DB | `data/energy.duckdb` |
| 4 | **Transformation** | dbt-duckdb (SQL) | Clean → model → test (medallion) | `transform/energy_dbt/` |
| 5 | **Orchestration** | Apache Airflow (standalone) | Schedule & run the pipeline daily | `orchestration/dags/…` |
| 6 | **BI / Serving** | Streamlit + Plotly | Interactive charts over the marts | `dashboard/app.py` |
| 7 | **Task runner** | `run.sh` (bash) | Single entry point all stages share | `run.sh` |

## 3. Data flow (the arrows)
1. **Source → Ingestion:** dlt issues an HTTP GET for the OWID CSV (with a GitHub
   fallback mirror), caches it to `data/raw/`, and parses it with pandas.
2. **Ingestion → Warehouse (RAW):** dlt loads the rows into DuckDB schema `raw`,
   table `energy` (`write_disposition="replace"`), handling typing & schema.
3. **Warehouse RAW → STAGING:** dbt builds `stg_energy` (a **view**) — selecting,
   renaming and casting the renewable-relevant columns, filtered to year ≥ 1985.
4. **STAGING → MARTS:** dbt builds two **tables**:
   - `fct_renewable_share` — renewable share + generation mix per country-year.
   - `mart_country_latest` — latest year per country, ranked by renewable share.
5. **Tests:** dbt runs 7 data tests (not_null / unique / range) against the models.
6. **Marts → Dashboard:** Streamlit opens DuckDB **read-only** and queries the
   marts to render a leaderboard bar chart and a time-series trend explorer.
7. **Orchestration wraps 2–5:** Airflow's `renewable_energy_pipeline` DAG runs
   `ingest → transform → test` daily, each task shelling out to `./run.sh`.

## 4. Layers (medallion model — show as nested zones inside the warehouse)
- 🟤 **Raw (bronze):** `raw.energy` — exactly as ingested by dlt.
- ⚪ **Staging (silver):** `main_staging.stg_energy` — cleaned & typed view.
- 🟡 **Marts (gold):** `main_marts.fct_renewable_share`, `main_marts.mart_country_latest`.

## 5. Environment / constraints (useful captions)
- Runs entirely **locally under `uv`**, Python **3.12**. **No Docker.**
- Airflow lives in an **isolated venv** (`.venv-airflow`) because its dependency
  pins conflict with dlt/dbt; its tasks call back into the project's `./run.sh`.

## 6. Mapping to Microsoft Fabric (optional comparison panel)
| This stack | Microsoft Fabric equivalent |
|------------|-----------------------------|
| dlt | Data Factory pipelines / Dataflows |
| DuckDB + dbt marts | OneLake Lakehouse + notebooks/SQL |
| dbt tests | Data quality / Purview |
| Airflow | Fabric pipeline orchestration |
| Streamlit | Power BI |

---

## 7. Diagrams to render

### 7a. End-to-end pipeline (primary schematic)
```mermaid
flowchart LR
    subgraph EXT["External"]
        SRC[("Our World in Data\nenergy CSV\n~17k rows")]
    end

    ING["dlt\ningestion pipeline\nenergy_pipeline.py"]

    subgraph DUCK["DuckDB — data/energy.duckdb"]
        RAW[["raw.energy\n(bronze)"]]
        STG[["stg_energy\nview (silver)"]]
        FCT[["fct_renewable_share\ntable (gold)"]]
        MART[["mart_country_latest\ntable (gold)"]]
    end

    subgraph DBT["dbt-duckdb"]
        T1["staging models"]
        T2["marts models"]
        T3["7 data tests"]
    end

    DASH["Streamlit + Plotly\ndashboard\n:8501"]

    SRC -->|HTTP GET| ING
    ING -->|load / replace| RAW
    RAW --> T1 --> STG
    STG --> T2 --> FCT --> MART
    T2 -.->|validate| T3
    MART -->|read-only SQL| DASH
    FCT -->|read-only SQL| DASH

    subgraph ORCH["Apache Airflow (standalone, .venv-airflow)"]
        DAG{{"renewable_energy_pipeline\n@daily"}}
    end
    DAG -. "task: ingest" .-> ING
    DAG -. "task: transform" .-> DBT
    DAG -. "task: test" .-> T3
```

### 7b. dbt lineage (data model schematic)
```mermaid
flowchart TD
    S(["source: raw.energy"]) --> STG["stg_energy (view)"]
    STG --> FCT["fct_renewable_share (table)"]
    FCT --> MART["mart_country_latest (table)"]
    FCT --> RANGE([test: share in 0–100%])
    MART --> UNIQ([test: iso_code unique + not null])
```

### 7c. Orchestration sequence (Airflow DAG)
```mermaid
sequenceDiagram
    participant A as Airflow Scheduler
    participant R as run.sh
    participant D as dlt
    participant DB as DuckDB
    participant T as dbt
    A->>R: ingest
    R->>D: python energy_pipeline.py
    D->>DB: load raw.energy
    A->>R: transform
    R->>T: dbt run
    T->>DB: build staging + marts
    A->>R: test
    R->>T: dbt test
    T->>DB: validate marts (7 tests)
```

### 7d. Deployment / process layout (where things run)
```mermaid
flowchart TB
    subgraph WSL["WSL2 host — no Docker"]
        subgraph V1[".venv (project)"]
            dlt & dbt & streamlit
        end
        subgraph V2[".venv-airflow (isolated)"]
            airflow["airflow standalone\nwebserver :8080\nscheduler · triggerer"]
        end
        FILE[("data/energy.duckdb\n(single file)")]
    end
    dlt --> FILE
    dbt --> FILE
    streamlit --> FILE
    airflow -->|BashOperator → ./run.sh| V1
```

---

## 8. Suggested visual style for the schematic
- **Left-to-right** main flow: Source → Ingest → Warehouse → Transform → Serve.
- Put the medallion layers (raw/staging/marts) as **stacked zones inside** the
  DuckDB box, colored bronze / silver / gold.
- Draw **Airflow as an orchestration band** above or below, with dotted arrows
  pointing at the ingest/transform/test stages it triggers.
- Label each box with its **technology** and **file path**.
- Optional side panel: the Fabric mapping table for the OSS-vs-proprietary story.
