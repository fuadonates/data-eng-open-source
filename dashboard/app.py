"""Streamlit dashboard over the dbt marts in DuckDB.

Run:
    uv run streamlit run dashboard/app.py
"""

from __future__ import annotations

from pathlib import Path

import duckdb
import plotly.express as px
import streamlit as st

DUCKDB_PATH = Path(__file__).resolve().parent.parent / "data" / "energy.duckdb"

st.set_page_config(page_title="Renewable Energy — OSS Data Stack", layout="wide")
st.title("🌱 Renewable Electricity — Open-Source Data Stack")
st.caption("dlt → DuckDB → dbt → Streamlit  ·  source: Our World in Data")


@st.cache_resource
def get_con() -> duckdb.DuckDBPyConnection:
    # read_only so the dashboard never blocks the pipeline writing the DB.
    return duckdb.connect(str(DUCKDB_PATH), read_only=True)


@st.cache_data
def q(sql: str):
    return get_con().execute(sql).df()


if not DUCKDB_PATH.exists():
    st.error(f"No database at {DUCKDB_PATH}. Run `make pipeline` first.")
    st.stop()

latest = q("select * from main_marts.mart_country_latest order by renewable_rank")
fct = q("select * from main_marts.fct_renewable_share")

latest_year = int(fct["year"].max())
st.metric("Latest data year", latest_year)

# --- Leaderboard ---------------------------------------------------------
st.subheader("Top countries by renewable electricity share (latest year each)")
top = latest.head(20)
fig = px.bar(
    top.sort_values("renewables_share_pct"),
    x="renewables_share_pct",
    y="country",
    orientation="h",
    labels={"renewables_share_pct": "Renewable share (%)", "country": ""},
)
st.plotly_chart(fig, use_container_width=True)

# --- Trend explorer ------------------------------------------------------
st.subheader("Renewable share over time")
countries = sorted(fct["country"].dropna().unique())
default = [c for c in ("Chile", "Germany", "United States", "China") if c in countries]
picked = st.multiselect("Countries", countries, default=default or countries[:3])
if picked:
    trend = fct[fct["country"].isin(picked)].sort_values("year")
    fig2 = px.line(
        trend,
        x="year",
        y="renewables_share_pct",
        color="country",
        labels={"renewables_share_pct": "Renewable share (%)", "year": "Year"},
    )
    st.plotly_chart(fig2, use_container_width=True)

with st.expander("Leaderboard table"):
    st.dataframe(latest, use_container_width=True)
