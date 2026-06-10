-- Fact: renewable electricity share & generation mix per country-year.
-- Derives a computed renewable share where the source value is missing but
-- generation figures exist.

with stg as (
    select * from {{ ref('stg_energy') }}
)

select
    country,
    iso_code,
    year,
    population,
    electricity_generation_twh,
    renewables_electricity_twh,
    solar_electricity_twh,
    wind_electricity_twh,
    hydro_electricity_twh,
    fossil_electricity_twh,

    coalesce(
        renewables_share_elec_pct,
        case
            when electricity_generation_twh > 0
            then 100.0 * renewables_electricity_twh / electricity_generation_twh
        end
    ) as renewables_share_pct,
    solar_share_elec_pct,
    wind_share_elec_pct,
    hydro_share_elec_pct
from stg
where electricity_generation_twh is not null
