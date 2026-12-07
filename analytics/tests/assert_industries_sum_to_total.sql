-- Rows at industry_level 'Industry' are documented as adding up to the total.
-- Checked on unadjusted national data; tolerance covers rounding of 16 figures.

with by_level as (

    select
        facts.ref_month,
        sum(facts.employment) filter (where industries.industry_level = 'Industry') as industries_total,
        max(facts.employment) filter (where industries.industry_level = 'Total') as published_total
    from {{ ref('fct_employment_by_industry_monthly') }} as facts
    join {{ ref('dim_industry') }} as industries
        on facts.industry_key = industries.industry_key
    where facts.geography_code = 'CA'
      and facts.seasonal_adjustment = 'Unadjusted'
    group by facts.ref_month

)

select *
from by_level
where abs(industries_total - published_total) > 1.0
