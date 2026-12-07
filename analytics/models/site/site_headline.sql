{{ config(location=site_file('headline')) }}

-- Headline numbers per place and month, for the tiles at the top of the page.
select
    {{ month_index('headline.ref_month') }} as m,
    places.geography_name as place,
    headline.* exclude (geography_code, ref_month)
from {{ ref('rpt_employment__headline') }} as headline
inner join {{ ref('dim_geography') }} as places
    on headline.geography_code = places.geography_code
order by place, m
