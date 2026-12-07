with source as (

    select * from {{ source('statcan', 'lfs_employment_by_class') }}

)

select
    {{ statcan_ref_month() }} as ref_month,
    "GEO" as geography,
    case "Class of worker"
        when 'Total employed, all classes of workers' then 'All classes'
        else "Class of worker"
    end as class_of_worker,
    {{ statcan_gender() }} as gender,
    "Statistics" as statistic,
    "Data type" as seasonal_adjustment,
    {{ statcan_measure_columns() }}
from source
