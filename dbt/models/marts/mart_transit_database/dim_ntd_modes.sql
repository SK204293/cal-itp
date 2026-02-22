{{ config(
    materialized='table',
    schema='marts_transit_database',
    tags=['marts', 'transit_database'],
    post_hook="{{ grant_select_on_schema(database=this.database, schema=this.schema) }}"
) }}

select
    {{ dbt_utils.generate_surrogate_key(['mode_code']) }} as mode_key,
    'BUS' as mode_code,
    'Bus' as mode_name,
    'FIXED_ROUTE' as mode_category,
    current_timestamp() as dbt_inserted_at,
    current_timestamp() as dbt_updated_at
union all
select
    {{ dbt_utils.generate_surrogate_key(['mode_code']) }} as mode_key,
    'RAIL' as mode_code,
    'Rail' as mode_name,
    'FIXED_ROUTE' as mode_category,
    current_timestamp() as dbt_inserted_at,
    current_timestamp() as dbt_updated_at
union all
select
    {{ dbt_utils.generate_surrogate_key(['mode_code']) }} as mode_key,
    'FERRY' as mode_code,
    'Ferry' as mode_name,
    'FIXED_ROUTE' as mode_category,
    current_timestamp() as dbt_inserted_at,
    current_timestamp() as dbt_updated_at
union all
select
    {{ dbt_utils.generate_surrogate_key(['mode_code']) }} as mode_key,
    'DEMAND_RESPONSE' as mode_code,
    'Demand Response' as mode_name,
    'DEMAND_RESPONSIVE' as mode_category,
    current_timestamp() as dbt_inserted_at,
    current_timestamp() as dbt_updated_at
