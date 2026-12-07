-- Full-time plus part-time must equal total employment. Checked on unadjusted
-- rows, where the identity holds exactly; seasonally adjusted components are
-- adjusted independently and can drift from the total by a few thousand.
-- Tolerance covers rounding of three figures to the nearest hundred persons.

select
    ref_month,
    geography_code,
    gender,
    age_group,
    employment,
    full_time_employment,
    part_time_employment
from {{ ref('fct_labour_force_monthly') }}
where seasonal_adjustment = 'Unadjusted'
  and abs(employment - (full_time_employment + part_time_employment)) > 0.2
