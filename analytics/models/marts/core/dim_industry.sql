-- Industry hierarchy from the employment-by-industry table, which carries the
-- most detail (it splits wholesale and retail trade; the wage and hours tables
-- stop one level above).

with members as (

    select
        member_id,
        parent_member_id,
        {{ statcan_industry_name('member_name') }} as industry_name,
        classification_code as naics_code
    from {{ ref('stg_statcan__members') }}
    where product_id = 14100355
      and dimension_name like 'North American Industry Classification System%'

)

select
    {{ slugify('industry.industry_name') }} as industry_key,
    industry.industry_name,
    coalesce(labels.industry_short_name, industry.industry_name) as industry_short_name,
    industry.naics_code,
    {{ slugify('parent.industry_name') }} as parent_industry_key,
    case
        when industry.parent_member_id is null then 'Total'
        when parent.parent_member_id is null then 'Sector'
        when grandparent.parent_member_id is null then 'Industry'
        else 'Sub-industry'
    end as industry_level,
    case
        when industry.parent_member_id is null then 'All industries'
        when parent.parent_member_id is null then industry.industry_name
        when grandparent.parent_member_id is null then parent.industry_name
        else grandparent.industry_name
    end as sector,
    industry.member_id as sort_order
from members as industry
left join members as parent
    on industry.parent_member_id = parent.member_id
left join members as grandparent
    on parent.parent_member_id = grandparent.member_id
left join {{ ref('industry_labels') }} as labels
    on {{ slugify('industry.industry_name') }} = labels.industry_key
