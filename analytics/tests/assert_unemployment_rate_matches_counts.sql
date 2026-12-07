-- The published unemployment rate should equal unemployment / labour force.
-- A mismatch means the pivot put a measure in the wrong column. Limited to
-- national totals, where rounding of the inputs cannot move the rate.

select
    ref_month,
    seasonal_adjustment,
    unemployment_rate,
    round(unemployment / labour_force * 100, 1) as recomputed_rate
from {{ ref('fct_labour_force_monthly') }}
where geography_code = 'CA'
  and gender = 'All genders'
  and age_group = '15 years and over'
  and seasonal_adjustment in ('Seasonally adjusted', 'Unadjusted')
  and abs(unemployment_rate - unemployment / labour_force * 100) > 0.1
