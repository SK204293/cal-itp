{% macro generate_surrogate_key(column_list) %}
    {%- if execute -%}
        {%- set col_names = column_list if column_list is iterable and column_list is not string else [column_list] -%}
    {%- else -%}
        {%- set col_names = [] -%}
    {%- endif -%}

    {% if target.type == 'snowflake' %}
        md5(
            {%- for col in col_names -%}
                cast({{ col }} as varchar) || '|'
            {%- endfor -%}
        )
    {% else %}
        dbt_utils.generate_surrogate_key({{ column_list }})
    {% endif %}
{% endmacro %}
