with source as (

    select * from {{ source('statcan', 'members') }}

)

select
    pid as product_id,
    dimension_position,
    dimension_name,
    member_id,
    parent_member_id,
    member_name,
    classification_code,
    coalesce(terminated, 0) = 1 as is_terminated
from source
