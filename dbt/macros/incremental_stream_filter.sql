{% macro incremental_stream_filter(source_table, stream_table) %}
    {%- if is_incremental() -%}
        -- Use Snowflake stream for incremental processing
        with stream_changes as (
            select
                *,
                metadata$action as dml_action,
                metadata$isupdate as is_update
            from {{ stream_table }}
        )
        select
            {{ expand_column_list(relation=source_table) }}
        from stream_changes
        where dml_action = 'INSERT'
            or (dml_action = 'UPDATE' and is_update = false)
    {%- else -%}
        -- Full refresh from source
        select * from {{ source_table }}
    {%- endif -%}
{% endmacro %}
