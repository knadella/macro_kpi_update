{{ config(location=site_file('lookups')) }}

-- Small reference lists the page needs: place and industry display order,
-- recession spans, and when StatCan released the data.
select 'place' as kind, geography_name as label, sort_order, null::integer as m_start, null::integer as m_end
from {{ ref('dim_geography') }}

union all

select 'industry', industry_short_name, sort_order, null, null
from {{ ref('dim_industry') }}
where industry_level in ('Total', 'Industry')

union all

select 'recession', label, row_number() over (order by recession_start),
    {{ month_index('recession_start') }}, {{ month_index('recession_end') }}
from {{ ref('recessions') }}

union all

select 'release', strftime(max(released_at), '%Y-%m-%dT%H:%M'), 0, null, {{ month_index('max(ref_month)') }}
from {{ ref('fct_labour_force_monthly') }}
