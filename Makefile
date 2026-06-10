.PHONY: help setup ingest transform test pipeline dashboard airflow clean

DBT_DIR := transform/energy_dbt

help:  ## Show this help
	@grep -E '^[a-zA-Z_-]+:.*?## .*$$' $(MAKEFILE_LIST) \
		| awk 'BEGIN {FS = ":.*?## "}; {printf "  \033[36m%-12s\033[0m %s\n", $$1, $$2}'

setup:  ## Install the core data stack (dlt, dbt, duckdb, streamlit)
	uv sync

ingest:  ## Run the dlt ingestion pipeline (OWID -> DuckDB raw layer)
	uv run python ingestion/energy_pipeline.py

transform:  ## Build dbt models (staging + marts)
	cd $(DBT_DIR) && DBT_PROFILES_DIR=. uv run dbt run

test:  ## Run dbt data tests
	cd $(DBT_DIR) && DBT_PROFILES_DIR=. uv run dbt test

pipeline: ingest transform test  ## Full pipeline: ingest -> transform -> test

dashboard:  ## Launch the Streamlit dashboard
	uv run streamlit run dashboard/app.py

airflow:  ## Start Airflow standalone (isolated venv, see orchestration/README.md)
	bash orchestration/run_airflow.sh

clean:  ## Remove the DuckDB warehouse and dbt artifacts
	rm -f data/energy.duckdb data/energy.duckdb.wal
	rm -rf $(DBT_DIR)/target $(DBT_DIR)/dbt_packages $(DBT_DIR)/logs
