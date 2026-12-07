{{ config(location=site_file('labour_force')) }}

-- Labour force cube: place x gender x age group x month, seasonally adjusted.
select
    {{ month_index() }} as m,
    places.geography_name as place,
    facts.gender,
    facts.age_group,
    facts.unemployment_rate,
    facts.employment_rate,
    facts.participation_rate,
    facts.employment,
    facts.full_time_employment,
    facts.part_time_employment,
    facts.unemployment,
    facts.employment_change_1m_se as se_1m,
    facts.employment_change_12m_se as se_12m
from {{ ref('fct_labour_force_monthly') }} as facts
inner join {{ ref('dim_geography') }} as places
    on facts.geography_code = places.geography_code
where facts.seasonal_adjustment = 'Seasonally adjusted'
order by place, gender, age_group, m
