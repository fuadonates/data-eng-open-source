-- Singular test: renewable share should sit within 0–100%.
-- Returns offending rows; dbt fails the test if any are returned.
select country, year, renewables_share_pct
from {{ ref('fct_renewable_share') }}
where renewables_share_pct is not null
  and (renewables_share_pct < 0 or renewables_share_pct > 100.5)
