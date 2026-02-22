{{ config(
    materialized='view',
    tags=['staging', 'airtable'],
) }}

with raw_services as (
    select
        service_id,
        organization_id,
        service_name,
        service_type,
        status,
        modified_time,
        loaded_at
    from {{ source('airtable', 'services') }}
)

select
    service_id,
    organization_id,
    service_name,
    coalesce(service_type, 'UNKNOWN') as service_type,
    coalesce(status, 'ACTIVE') as status,
    modified_time,
    loaded_at,
    current_timestamp() as dbt_updated_at
from raw_services
where service_id is not null
