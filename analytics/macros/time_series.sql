{#-
    Period-over-period helpers for monthly series.

    months_ago looks up the value exactly N calendar months earlier using a
    RANGE frame, so a missing month yields NULL rather than silently comparing
    against whichever row happens to come before it (which lag() would do).
-#}

{% macro months_ago(column, months, partition_by) -%}
    first_value({{ column }}) over (
        partition by {{ partition_by | join(', ') }}
        order by ref_month
        range between interval {{ months }} month preceding
                  and interval {{ months }} month preceding
    )
{%- endmacro %}


{% macro change_over(column, months, partition_by, digits=1) -%}
    round({{ column }} - {{ months_ago(column, months, partition_by) }}, {{ digits }})
{%- endmacro %}


{% macro growth_over(column, months, partition_by, digits=2) -%}
    round(({{ column }} / nullif({{ months_ago(column, months, partition_by) }}, 0) - 1) * 100, {{ digits }})
{%- endmacro %}


{#-
    Month-to-month moves in unadjusted data are mostly seasonal pattern, so
    short-run changes are only published for adjusted and trend-cycle rows.
-#}
{% macro adjusted_only(expression) -%}
    case when seasonal_adjustment <> 'Unadjusted' then {{ expression }} end
{%- endmacro %}
