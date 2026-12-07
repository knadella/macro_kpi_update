-- The headline series for the employment page: one row per geography and
-- month, seasonally adjusted, everyone aged 15 and over. Wages are the
-- exception: StatCan publishes them unadjusted, so only the level and the
-- year-over-year growth are carried.

with labour_force as (

    select * from {{ ref('fct_labour_force_monthly') }}
    where seasonal_adjustment = 'Seasonally adjusted'
      and gender = 'All genders'
      and age_group = '15 years and over'

),

duration as (

    select * from {{ ref('fct_unemployment_duration_monthly') }}
    where seasonal_adjustment = 'Seasonally adjusted'
      and gender = 'All genders'
      and age_group = '15 years and over'

),

wages as (

    select * from {{ ref('fct_wages_by_industry_monthly') }}
    where industry_key = 'all_industries'
      and type_of_work = 'All employees'
      and gender = 'All genders'
      and age_group = '15 years and over'

)

select
    labour_force.geography_code,
    labour_force.ref_month,

    labour_force.unemployment_rate,
    labour_force.unemployment_rate_change_1m,
    labour_force.unemployment_rate_change_12m,

    labour_force.employment,
    labour_force.employment_change_1m,
    labour_force.employment_change_3m_avg,
    labour_force.employment_growth_12m_pct,
    -- 95% margin of error on the monthly change, as StatCan reports it
    round(1.96 * labour_force.employment_change_1m_se, 1) as employment_change_1m_margin,
    abs(labour_force.employment_change_1m) > 1.96 * labour_force.employment_change_1m_se
        as is_employment_change_1m_significant,

    labour_force.employment_rate,
    labour_force.employment_rate_change_12m,
    labour_force.participation_rate,
    labour_force.participation_rate_change_12m,

    duration.long_term_share_pct,
    duration.long_term_share_change_12m,
    duration.average_weeks_unemployed,

    wages.average_hourly_wage,
    wages.average_hourly_wage_growth_12m_pct

from labour_force
left join duration
    on labour_force.geography_code = duration.geography_code
    and labour_force.ref_month = duration.ref_month
left join wages
    on labour_force.geography_code = wages.geography_code
    and labour_force.ref_month = wages.ref_month
