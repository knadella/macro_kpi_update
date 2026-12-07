{{ config(location=site_file('unemployment_duration')) }}

-- Duration cube: place x age group x gender x month, seasonally adjusted.
select
    {{ month_index() }} as m,
    places.geography_name as place,
    facts.age_group,
    facts.gender,
    facts.long_term_share_pct,
    facts.average_weeks_unemployed,
    facts.unemployed_27_weeks_plus
from {{ ref('fct_unemployment_duration_monthly') }} as facts
inner join {{ ref('dim_geography') }} as places
    on facts.geography_code = places.geography_code
where facts.seasonal_adjustment = 'Seasonally adjusted'
order by place, age_group, gender, m
