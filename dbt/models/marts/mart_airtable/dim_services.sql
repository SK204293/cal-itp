{{ config(
    materialized='table',
    schema='marts_airtable',
    tags=['marts', 'airtable'],
    post_hook="{{ grant_select_on_schema(database=this.database, schema=this.schema) }}"
) }}

with services as (
    select
        service_id,
        organization_id,
        service_name,
        service_type,
        status
    from {{ ref('stg_airtable__services') }}
)

select
    {{ dbt_utils.generate_surrogate_key(['service_id']) }} as service_key,
    service_id,
    organization_id,
    service_name,
    service_type,
    status,
    current_timestamp() as dbt_inserted_at,
    current_timestamp() as dbt_updated_at
from services
