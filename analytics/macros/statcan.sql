{#- Helpers for the column layout every StatCan full-table CSV shares. -#}

{% macro statcan_ref_month(column='"REF_DATE"') -%}
    cast({{ column }} || '-01' as date)
{%- endmacro %}


{#- The value and lineage columns, identical in every table. -#}
{% macro statcan_measure_columns() -%}
    "UOM" as unit,
    "SCALAR_FACTOR" as scalar_factor,
    cast("VALUE" as double) as value,
    "STATUS" as status,
    cast(replace("VECTOR", 'v', '') as bigint) as vector_id,
    "COORDINATE" as coordinate,
    cast(_release_time as timestamp) as released_at
{%- endmacro %}


{% macro statcan_gender(column='"Gender"') -%}
    case {{ column }} when 'Total - Gender' then 'All genders' else {{ column }} end
{%- endmacro %}


{#- "Manufacturing [31-33]" -> "Manufacturing"; every table's total -> "All industries". -#}
{% macro statcan_industry_name(column) -%}
    case
        when {{ column }} like 'Total %all industries%' then 'All industries'
        else trim(regexp_replace({{ column }}, '\s*\[[^\]]*\]\s*$', ''))
    end
{%- endmacro %}


{% macro statcan_naics_code(column) -%}
    nullif(regexp_extract({{ column }}, '\[([^\]]*)\]\s*$', 1), '')
{%- endmacro %}


{% macro slugify(expression) -%}
    trim(regexp_replace(lower({{ expression }}), '[^a-z0-9]+', '_', 'g'), '_')
{%- endmacro %}


{#- Turn the Statistics dimension into columns: one row per series and month. -#}
{% macro pivot_statistics() -%}
    max(value) filter (where statistic = 'Estimate') as value,
    max(value) filter (where statistic = 'Standard error of estimate') as standard_error,
    max(value) filter (where statistic = 'Standard error of month-to-month change') as standard_error_monthly_change,
    max(value) filter (where statistic = 'Standard error of year-over-year change') as standard_error_yearly_change
{%- endmacro %}
