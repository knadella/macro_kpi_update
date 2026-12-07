with source as (

    select * from {{ source('statcan', 'lfs_characteristics') }}

)

select
    {{ statcan_ref_month() }} as ref_month,
    "GEO" as geography,
    "Labour force characteristics" as characteristic,
    {{ statcan_gender() }} as gender,
    "Age group" as age_group,
    "Statistics" as statistic,
    "Data type" as seasonal_adjustment,
    {{ statcan_measure_columns() }}
from source
