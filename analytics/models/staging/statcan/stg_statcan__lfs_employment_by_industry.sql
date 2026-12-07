with source as (

    select * from {{ source('statcan', 'lfs_employment_by_industry') }}

)

select
    {{ statcan_ref_month() }} as ref_month,
    "GEO" as geography,
    {{ statcan_industry_name('"North American Industry Classification System (NAICS)"') }} as industry,
    {{ statcan_naics_code('"North American Industry Classification System (NAICS)"') }} as naics_code,
    "Statistics" as statistic,
    "Data type" as seasonal_adjustment,
    {{ statcan_measure_columns() }}
from source
