with source as (

    select * from {{ source('statcan', 'lfs_wages_by_industry') }}

)

select
    {{ statcan_ref_month() }} as ref_month,
    "GEO" as geography,
    "Wages" as wage_measure,
    case "Type of work"
        when 'Both full- and part-time employees' then 'All employees'
        when 'Full-time employees' then 'Full-time'
        when 'Part-time employees' then 'Part-time'
        else "Type of work"
    end as type_of_work,
    {{ statcan_industry_name('"North American Industry Classification System (NAICS)"') }} as industry,
    {{ statcan_naics_code('"North American Industry Classification System (NAICS)"') }} as naics_code,
    {{ statcan_gender() }} as gender,
    "Age group" as age_group,
    -- The table has no Data type dimension: it is published unadjusted only.
    'Unadjusted' as seasonal_adjustment,
    {{ statcan_measure_columns() }}
from source
