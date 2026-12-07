{#- Months since January 1976 as a small integer: the page's shared time axis. -#}
{% macro month_index(column='ref_month') -%}
    cast(datediff('month', date '1976-01-01', {{ column }}) as integer)
{%- endmacro %}

{% macro site_file(name) -%}
    {{ return('../dashboard/data/' ~ name ~ '.parquet') }}
{%- endmacro %}


{#-
    One wage measure as its own file. The pay cube has 2.2 million rows, so
    the page downloads only the measure a reader asks for (about 3 MB each)
    instead of every measure at once.
-#}
{% macro site_wage_measure(column, decimals) %}
select
    {{ month_index() }} as m,
    places.geography_name as place,
    industries.industry_short_name as industry,
    facts.type_of_work,
    facts.gender,
    facts.age_group,
    cast(facts.{{ column }} as decimal(9, {{ decimals }})) as {{ column }}
from {{ ref('fct_wages_by_industry_monthly') }} as facts
inner join {{ ref('dim_geography') }} as places
    on facts.geography_code = places.geography_code
inner join {{ ref('dim_industry') }} as industries
    on facts.industry_key = industries.industry_key
where facts.{{ column }} is not null
order by place, industry, type_of_work, gender, age_group, m
{% endmacro %}
