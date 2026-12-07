-- The Labour Force Survey is released about a week after the reference month
-- ends, so the latest month should never be more than ~75 days old. A failure
-- means the ingestion has stopped running or StatCan has retired the table.

{{ config(severity = 'warn') }}

select max(ref_month) as latest_month
from {{ ref('fct_labour_force_monthly') }}
having max(ref_month) < current_date - interval 75 day
