{{ config(
    materialized='view',
    tags=['staging', 'transit_database'],
) }}

with raw_agencies as (
    select
        agency_id,
        agency_name,
        state_code,
        city,
        status,
        loaded_at
    from {{ source('transit_database', 'ntd_agencies') }}
)

select
    agency_id,
    agency_name,
    state_code,
    city,
    coalesce(status, 'ACTIVE') as status,
    loaded_at,
    current_timestamp() as dbt_updated_at
from raw_agencies
where agency_id is not null
