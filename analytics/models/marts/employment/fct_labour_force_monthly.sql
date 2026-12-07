-- Headline labour market measures, one row per month, geography, gender, age
-- group and adjustment. Counts are in thousands of persons; rates in percent.

{% set series = ['geography', 'gender', 'age_group', 'seasonal_adjustment'] %}

with long as (

    select * from {{ ref('int_lfs__characteristics_long') }}

),

geographies as (

    select * from {{ ref('dim_geography') }}

),

pivoted as (

    select
        ref_month,
        geography,
        gender,
        age_group,
        seasonal_adjustment,

        max(value) filter (where characteristic = 'Population') as population,
        max(value) filter (where characteristic = 'Labour force') as labour_force,
        max(value) filter (where characteristic = 'Employment') as employment,
        max(value) filter (where characteristic = 'Full-time employment') as full_time_employment,
        max(value) filter (where characteristic = 'Part-time employment') as part_time_employment,
        max(value) filter (where characteristic = 'Unemployment') as unemployment,
        max(value) filter (where characteristic = 'Unemployment rate') as unemployment_rate,
        max(value) filter (where characteristic = 'Participation rate') as participation_rate,
        max(value) filter (where characteristic = 'Employment rate') as employment_rate,

        max(standard_error) filter (where characteristic = 'Employment') as employment_se,
        max(standard_error_monthly_change) filter (where characteristic = 'Employment') as employment_change_1m_se,
        max(standard_error_yearly_change) filter (where characteristic = 'Employment') as employment_change_12m_se,
        max(standard_error) filter (where characteristic = 'Unemployment rate') as unemployment_rate_se,
        max(standard_error_monthly_change) filter (where characteristic = 'Unemployment rate') as unemployment_rate_change_1m_se,

        max(released_at) as released_at
    from long
    group by all

),

with_changes as (

    select
        *,

        {{ adjusted_only(change_over('employment', 1, series)) }} as employment_change_1m,
        {{ adjusted_only('round(' ~ change_over('employment', 3, series) ~ ' / 3, 1)') }} as employment_change_3m_avg,
        {{ change_over('employment', 12, series) }} as employment_change_12m,
        {{ growth_over('employment', 12, series) }} as employment_growth_12m_pct,

        {{ adjusted_only(change_over('full_time_employment', 1, series)) }} as full_time_change_1m,
        {{ adjusted_only(change_over('part_time_employment', 1, series)) }} as part_time_change_1m,

        {{ adjusted_only(change_over('unemployment_rate', 1, series)) }} as unemployment_rate_change_1m,
        {{ change_over('unemployment_rate', 12, series) }} as unemployment_rate_change_12m,
        {{ change_over('participation_rate', 12, series) }} as participation_rate_change_12m,
        {{ change_over('employment_rate', 12, series) }} as employment_rate_change_12m,

        {{ growth_over('population', 12, series) }} as population_growth_12m_pct
    from pivoted

)

select
    with_changes.ref_month,
    geographies.geography_code,
    with_changes.gender,
    with_changes.age_group,
    with_changes.seasonal_adjustment,

    with_changes.population,
    with_changes.labour_force,
    with_changes.employment,
    with_changes.full_time_employment,
    with_changes.part_time_employment,
    with_changes.unemployment,
    with_changes.unemployment_rate,
    with_changes.participation_rate,
    with_changes.employment_rate,

    with_changes.employment_change_1m,
    with_changes.employment_change_3m_avg,
    with_changes.employment_change_12m,
    with_changes.employment_growth_12m_pct,
    with_changes.full_time_change_1m,
    with_changes.part_time_change_1m,
    with_changes.unemployment_rate_change_1m,
    with_changes.unemployment_rate_change_12m,
    with_changes.participation_rate_change_12m,
    with_changes.employment_rate_change_12m,
    with_changes.population_growth_12m_pct,

    with_changes.employment_se,
    with_changes.employment_change_1m_se,
    with_changes.employment_change_12m_se,
    with_changes.unemployment_rate_se,
    with_changes.unemployment_rate_change_1m_se,

    with_changes.released_at
from with_changes
left join geographies
    on with_changes.geography = geographies.geography_name
