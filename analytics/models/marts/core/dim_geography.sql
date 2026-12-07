select
    geography_code,
    geography_name,
    sgc_code,
    geography_level,
    region,
    sort_order
from {{ ref('geographies') }}
