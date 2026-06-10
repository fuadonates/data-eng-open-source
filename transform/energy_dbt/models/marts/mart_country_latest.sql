-- Mart: the most recent year of data per country, ranked by renewable share.
-- Powers the "leaderboard" view in the Streamlit dashboard.

with fct as (
    select * from {{ ref('fct_renewable_share') }}
    where renewables_share_pct is not null
),

latest as (
    select
        *,
        row_number() over (
            partition by iso_code order by year desc
        ) as rn
    from fct
)

select
    country,
    iso_code,
    year,
    population,
    electricity_generation_twh,
    renewables_share_pct,
    solar_share_elec_pct,
    wind_share_elec_pct,
    hydro_share_elec_pct,
    rank() over (order by renewables_share_pct desc) as renewable_rank
from latest
where rn = 1
