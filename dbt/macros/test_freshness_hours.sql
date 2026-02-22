{% macro freshness_hours(freshness_hours) %}
    {%- set error_days = freshness_hours / 24 -%}
    {%- set warn_days = error_days * 0.5 -%}
    {
        warn_after: { count: {{ warn_days | int }}, period: day },
        error_after: { count: {{ error_days | int }}, period: day }
    }
{% endmacro %}
