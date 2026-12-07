-- Month spine covering the Labour Force Survey's history, with recession flags.

with bounds as (

    select
        min(ref_month) as first_month,
        max(ref_month) as last_month
    from {{ ref('int_lfs__characteristics_long') }}

),

spine as (

    select
        cast(unnest(generate_series(first_month, last_month, interval 1 month)) as date) as ref_month
    from bounds

),

recessions as (

    select * from {{ ref('recessions') }}

)

select
    spine.ref_month,
    year(spine.ref_month) as year,
    quarter(spine.ref_month) as quarter,
    month(spine.ref_month) as month_number,
    strftime(spine.ref_month, '%b %Y') as month_label,
    year(spine.ref_month) || '-Q' || quarter(spine.ref_month) as quarter_label,
    recessions.label is not null as is_recession,
    recessions.label as recession_label
from spine
left join recessions
    on spine.ref_month between recessions.recession_start and recessions.recession_end
