-- Employee wages, one row per month, geography, industry, type of work, gender
-- and age group. Unadjusted, so only year-over-year growth is derived.
-- Employees in thousands; wages in current dollars.

{% set series = ['geography', 'industry', 'type_of_work', 'gender', 'age_group'] %}

with staged as (

    select * from {{ ref('stg_statcan__lfs_wages_by_industry') }}

),

geographies as (

    select * from {{ ref('dim_geography') }}

),

pivoted as (

    select
        ref_month,
        geography,
        industry,
        type_of_work,
        gender,
        age_group,
        any_value(seasonal_adjustment) as seasonal_adjustment,

        max(value) filter (where wage_measure = 'Total employees, all wages') as employees,
        max(value) filter (where wage_measure = 'Average hourly wage rate') as average_hourly_wage,
        max(value) filter (where wage_measure = 'Median hourly wage rate') as median_hourly_wage,
        max(value) filter (where wage_measure = 'Average weekly wage rate') as average_weekly_wage,
        max(value) filter (where wage_measure = 'Median weekly wage rate') as median_weekly_wage,

        max(released_at) as released_at
    from staged
    where value is not null
    group by all

),

with_changes as (

    select
        *,
        {{ growth_over('average_hourly_wage', 12, series) }} as average_hourly_wage_growth_12m_pct,
        {{ growth_over('median_hourly_wage', 12, series) }} as median_hourly_wage_growth_12m_pct,
        {{ growth_over('average_weekly_wage', 12, series) }} as average_weekly_wage_growth_12m_pct,
        {{ growth_over('employees', 12, series) }} as employees_growth_12m_pct
    from pivoted

)

select
    with_changes.ref_month,
    geographies.geography_code,
    {{ slugify('with_changes.industry') }} as industry_key,
    with_changes.type_of_work,
    with_changes.gender,
    with_changes.age_group,
    with_changes.seasonal_adjustment,

    with_changes.employees,
    with_changes.average_hourly_wage,
    with_changes.median_hourly_wage,
    with_changes.average_weekly_wage,
    with_changes.median_weekly_wage,

    with_changes.average_hourly_wage_growth_12m_pct,
    with_changes.median_hourly_wage_growth_12m_pct,
    with_changes.average_weekly_wage_growth_12m_pct,
    with_changes.employees_growth_12m_pct,

    with_changes.released_at
from with_changes
left join geographies
    on with_changes.geography = geographies.geography_name
