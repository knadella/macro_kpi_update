-- Who is working: unemployment by age group and core-age employment by gender.
-- One row per geography and month, seasonally adjusted.

select
    geography_code,
    ref_month,

    max(unemployment_rate) filter (where gender = 'All genders' and age_group = '15 to 24 years')
        as unemployment_rate_15_to_24,
    max(unemployment_rate) filter (where gender = 'All genders' and age_group = '25 to 54 years')
        as unemployment_rate_25_to_54,
    max(unemployment_rate) filter (where gender = 'All genders' and age_group = '55 years and over')
        as unemployment_rate_55_plus,

    -- Core working age (25 to 54) strips out students and retirees, so the
    -- gap between men and women is not distorted by an ageing population.
    max(employment_rate) filter (where gender = 'Men+' and age_group = '25 to 54 years')
        as employment_rate_25_to_54_men,
    max(employment_rate) filter (where gender = 'Women+' and age_group = '25 to 54 years')
        as employment_rate_25_to_54_women

from {{ ref('fct_labour_force_monthly') }}
where seasonal_adjustment = 'Seasonally adjusted'
group by geography_code, ref_month
