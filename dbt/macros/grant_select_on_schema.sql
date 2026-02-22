{% macro grant_select_on_schema(database, schema, role='DBT_PROD_ROLE') %}
    {%- if execute -%}
        {%- set sql -%}
            grant select on all tables in schema {{ database }}.{{ schema }} to {{ role }};
            grant select on all views in schema {{ database }}.{{ schema }} to {{ role }};
        {%- endset -%}
        {%- do run_query(sql) -%}
    {%- endif -%}
{% endmacro %}
