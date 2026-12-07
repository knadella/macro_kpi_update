{{ config(location=site_file('industry')) }}

-- Industry cube: place x industry x month, seasonally adjusted. Only the
-- total and the industries that add up to it.
select
    {{ month_index() }} as m,
    places.geography_name as place,
    industries.industry_short_name as industry,
    facts.employment,
    facts.employment_change_1m_se as se_1m,
    facts.employment_change_12m_se as se_12m
from {{ ref('fct_employment_by_industry_monthly') }} as facts
inner join {{ ref('dim_geography') }} as places
    on facts.geography_code = places.geography_code
inner join {{ ref('dim_industry') }} as industries
    on facts.industry_key = industries.industry_key
where facts.seasonal_adjustment = 'Seasonally adjusted'
  and industries.industry_level in ('Total', 'Industry')
order by place, industry, m
