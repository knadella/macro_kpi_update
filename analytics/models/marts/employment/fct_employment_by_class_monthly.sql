-- Employment by class of worker (public, private, self-employed), one row per
-- month, geography, class, gender and adjustment. Thousands of persons.

{% set series = ['geography', 'class_of_worker', 'gender', 'seasonal_adjustment'] %}

with staged as (

    select * from {{ ref('stg_statcan__lfs_employment_by_class') }}

),

geographies as (

    select * from {{ ref('dim_geography') }}

),

estimates as (

    select
        ref_month,
        geography,
        class_of_worker,
        gender,
        seasonal_adjustment,
        {{ pivot_statistics() }},
        max(released_at) as released_at
    from staged
    group by all

),

with_changes as (

    select
        *,
        {{ adjusted_only(change_over('value', 1, series)) }} as employment_change_1m,
        {{ change_over('value', 12, series) }} as employment_change_12m,
        {{ growth_over('value', 12, series) }} as employment_growth_12m_pct,
        round(
            value / nullif(max(value) filter (where class_of_worker = 'All classes') over (
                partition by ref_month, geography, gender, seasonal_adjustment
            ), 0) * 100,
            2
        ) as share_of_employment_pct
    from estimates
    where value is not null

)

select
    with_changes.ref_month,
    geographies.geography_code,
    with_changes.class_of_worker,
    with_changes.gender,
    with_changes.seasonal_adjustment,

    with_changes.value as employment,
    with_changes.employment_change_1m,
    with_changes.employment_change_12m,
    with_changes.employment_growth_12m_pct,
    with_changes.share_of_employment_pct,

    with_changes.standard_error as employment_se,
    with_changes.standard_error_monthly_change as employment_change_1m_se,
    with_changes.standard_error_yearly_change as employment_change_12m_se,

    with_changes.released_at
from with_changes
left join geographies
    on with_changes.geography = geographies.geography_name
