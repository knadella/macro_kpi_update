-- One row per series and month, with the standard error alongside the estimate.

with staged as (

    select * from {{ ref('stg_statcan__lfs_unemployment_duration') }}

),

pivoted as (

    select
        ref_month,
        geography,
        duration,
        age_group,
        gender,
        seasonal_adjustment,
        max(value) filter (where statistic = 'Estimate') as value,
        max(value) filter (where statistic = 'Standard error of estimate') as standard_error,
        max(released_at) as released_at
    from staged
    group by all

)

select * from pivoted
where value is not null
