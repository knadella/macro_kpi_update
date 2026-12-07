{{ config(location=site_file('class_of_worker')) }}

-- Class of worker cube: place x class x gender x month, seasonally adjusted.
select
    {{ month_index() }} as m,
    places.geography_name as place,
    facts.class_of_worker,
    facts.gender,
    facts.employment,
    facts.employment_change_1m_se as se_1m,
    facts.employment_change_12m_se as se_12m
from {{ ref('fct_employment_by_class_monthly') }} as facts
inner join {{ ref('dim_geography') }} as places
    on facts.geography_code = places.geography_code
where facts.seasonal_adjustment = 'Seasonally adjusted'
order by place, class_of_worker, gender, m
