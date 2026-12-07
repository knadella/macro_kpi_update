-- How long the unemployed have been looking, one row per month, geography, age
-- group, gender and adjustment. Counts in thousands of persons.

{% set series = ['geography', 'age_group', 'gender', 'seasonal_adjustment'] %}

with long as (

    select * from {{ ref('int_lfs__unemployment_duration_long') }}

),

geographies as (

    select * from {{ ref('dim_geography') }}

),

pivoted as (

    select
        ref_month,
        geography,
        age_group,
        gender,
        seasonal_adjustment,

        max(value) filter (where duration = 'Total unemployed, all weeks') as unemployed,
        max(value) filter (where duration = '1 to 4 weeks') as unemployed_1_to_4_weeks,
        max(value) filter (where duration = '5 to 13 weeks') as unemployed_5_to_13_weeks,
        max(value) filter (where duration = '14 to 26 weeks') as unemployed_14_to_26_weeks,
        max(value) filter (where duration = 'Less than 27 weeks') as unemployed_under_27_weeks,
        max(value) filter (where duration = '27 weeks or more') as unemployed_27_weeks_plus,
        max(value) filter (where duration = '52 weeks or more') as unemployed_52_weeks_plus,
        max(value) filter (where duration = 'Duration unknown') as unemployed_duration_unknown,

        max(value) filter (where duration = 'Percentage unemployed 27 weeks or more') as long_term_share_pct,
        max(value) filter (where duration = 'Percentage unemployed less than 27 weeks') as short_term_share_pct,
        max(value) filter (where duration = 'Average weeks unemployed, no top-code') as average_weeks_unemployed,

        max(standard_error) filter (where duration = 'Percentage unemployed 27 weeks or more') as long_term_share_pct_se,

        max(released_at) as released_at
    from long
    group by all

),

with_changes as (

    select
        *,
        {{ change_over('long_term_share_pct', 12, series) }} as long_term_share_change_12m,
        {{ change_over('average_weeks_unemployed', 12, series) }} as average_weeks_change_12m
    from pivoted

)

select
    with_changes.ref_month,
    geographies.geography_code,
    with_changes.age_group,
    with_changes.gender,
    with_changes.seasonal_adjustment,

    with_changes.unemployed,
    with_changes.unemployed_1_to_4_weeks,
    with_changes.unemployed_5_to_13_weeks,
    with_changes.unemployed_14_to_26_weeks,
    with_changes.unemployed_under_27_weeks,
    with_changes.unemployed_27_weeks_plus,
    with_changes.unemployed_52_weeks_plus,
    with_changes.unemployed_duration_unknown,

    with_changes.long_term_share_pct,
    with_changes.short_term_share_pct,
    with_changes.average_weeks_unemployed,
    with_changes.long_term_share_change_12m,
    with_changes.average_weeks_change_12m,

    with_changes.long_term_share_pct_se,

    with_changes.released_at
from with_changes
left join geographies
    on with_changes.geography = geographies.geography_name
