with source as (

    select * from {{ source('statcan', 'lfs_unemployment_duration') }}

)

select
    {{ statcan_ref_month() }} as ref_month,
    "GEO" as geography,
    "Duration of unemployment" as duration,
    "Age group" as age_group,
    {{ statcan_gender() }} as gender,
    "Statistics" as statistic,
    "Data type" as seasonal_adjustment,
    {{ statcan_measure_columns() }}
from source
