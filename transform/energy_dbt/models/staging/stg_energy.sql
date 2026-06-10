-- Staging: select & lightly clean the renewable-relevant columns from raw OWID.
-- Kept narrow on purpose so downstream marts are readable.

with source as (
    select * from {{ source('raw', 'energy') }}
),

renamed as (
    select
        country,
        iso_code,
        cast(year as integer)                          as year,
        cast(population as bigint)                      as population,
        cast(gdp as double)                             as gdp,

        -- Electricity generation (TWh)
        cast(electricity_generation as double)          as electricity_generation_twh,
        cast(renewables_electricity as double)          as renewables_electricity_twh,
        cast(solar_electricity as double)               as solar_electricity_twh,
        cast(wind_electricity as double)                as wind_electricity_twh,
        cast(hydro_electricity as double)               as hydro_electricity_twh,
        cast(fossil_electricity as double)              as fossil_electricity_twh,

        -- Share of electricity from renewables (%)
        cast(renewables_share_elec as double)           as renewables_share_elec_pct,
        cast(solar_share_elec as double)                as solar_share_elec_pct,
        cast(wind_share_elec as double)                 as wind_share_elec_pct,
        cast(hydro_share_elec as double)                as hydro_share_elec_pct
    from source
)

select * from renamed
where year >= 1985
