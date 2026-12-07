-- Where the jobs are: the latest month by industry for each geography, with
-- the change from a year earlier and what the industry pays.

with industries as (

    select * from {{ ref('dim_industry') }}
    where industry_level = 'Industry'

),

employment as (

    select * from {{ ref('fct_employment_by_industry_monthly') }}
    where seasonal_adjustment = 'Seasonally adjusted'
    qualify ref_month = max(ref_month) over ()

),

wages as (

    select * from {{ ref('fct_wages_by_industry_monthly') }}
    where type_of_work = 'All employees'
      and gender = 'All genders'
      and age_group = '15 years and over'
    qualify ref_month = max(ref_month) over ()

)

select
    employment.geography_code,
    employment.ref_month,
    industries.industry_key,
    industries.industry_name,
    industries.sector,
    industries.sort_order,

    employment.employment,
    employment.share_of_employment_pct,
    employment.employment_change_12m,
    employment.employment_growth_12m_pct,
    round(1.96 * employment.employment_change_12m_se, 1) as employment_change_12m_margin,
    abs(employment.employment_change_12m) > 1.96 * employment.employment_change_12m_se
        as is_employment_change_12m_significant,

    wages.average_hourly_wage,
    wages.average_hourly_wage_growth_12m_pct

from employment
inner join industries
    on employment.industry_key = industries.industry_key
left join wages
    on employment.geography_code = wages.geography_code
    and employment.industry_key = wages.industry_key
