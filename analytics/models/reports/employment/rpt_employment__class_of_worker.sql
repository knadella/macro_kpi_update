-- Public sector, private sector and self-employment, in thousands. One row per
-- geography and month, seasonally adjusted. The page indexes these to the
-- start of whatever period the reader picks.

select
    geography_code,
    ref_month,
    max(employment) filter (where class_of_worker = 'Public sector employees') as public_sector_employment,
    max(employment) filter (where class_of_worker = 'Private sector employees') as private_sector_employment,
    max(employment) filter (where class_of_worker = 'Self-employed') as self_employment
from {{ ref('fct_employment_by_class_monthly') }}
where seasonal_adjustment = 'Seasonally adjusted'
  and gender = 'All genders'
group by geography_code, ref_month
