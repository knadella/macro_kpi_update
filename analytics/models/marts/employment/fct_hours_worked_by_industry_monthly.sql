-- Actual hours worked at the main job, one row per month and industry.
-- Canada only, seasonally adjusted; thousands of hours per week.

{% set series = ['geography', 'industry', 'seasonal_adjustment'] %}

with staged as (

    select * from {{ ref('stg_statcan__lfs_hours_by_industry') }}

),

geographies as (

    select * from {{ ref('dim_geography') }}

),

estimates as (

    select
        ref_month,
        geography,
        industry,
        seasonal_adjustment,
        {{ pivot_statistics() }},
        max(released_at) as released_at
    from staged
    group by all

),

with_changes as (

    select
        *,
        {{ growth_over('value', 1, series) }} as hours_growth_1m_pct,
        {{ growth_over('value', 12, series) }} as hours_growth_12m_pct
    from estimates
    where value is not null

)

select
    with_changes.ref_month,
    geographies.geography_code,
    {{ slugify('with_changes.industry') }} as industry_key,
    with_changes.seasonal_adjustment,

    with_changes.value as hours_worked,
    with_changes.hours_growth_1m_pct,
    with_changes.hours_growth_12m_pct,

    with_changes.standard_error as hours_worked_se,
    with_changes.standard_error_monthly_change as hours_change_1m_se,
    with_changes.standard_error_yearly_change as hours_change_12m_se,

    with_changes.released_at
from with_changes
left join geographies
    on with_changes.geography = geographies.geography_name
