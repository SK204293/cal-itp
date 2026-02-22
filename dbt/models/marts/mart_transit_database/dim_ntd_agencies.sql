{{ config(
    materialized='table',
    schema='marts_transit_database',
    cluster_by=['agency_id'],
    tags=['marts', 'transit_database'],
    post_hook="{{ grant_select_on_schema(database=this.database, schema=this.schema) }}"
) }}

with agencies as (
    select
        agency_id,
        agency_name,
        state_code,
        city,
        status
    from {{ ref('stg_transit_database__ntd_agencies') }}
)

select
    {{ dbt_utils.generate_surrogate_key(['agency_id']) }} as agency_key,
    agency_id,
    agency_name,
    state_code,
    city,
    status,
    current_timestamp() as dbt_inserted_at,
    current_timestamp() as dbt_updated_at
from agencies
