-- One row per series and month: the Statistics dimension becomes columns, and
-- cells StatCan suppressed or never published are dropped.

with staged as (

    select * from {{ ref('stg_statcan__lfs_characteristics') }}

),

pivoted as (

    select
        ref_month,
        geography,
        characteristic,
        gender,
        age_group,
        seasonal_adjustment,
        {{ pivot_statistics() }},
        max(released_at) as released_at
    from staged
    group by all

)

select * from pivoted
where value is not null
