{{ config(
    materialized='view',
    tags=['staging', 'airtable'],
) }}

with raw_orgs as (
    select
        organization_id,
        organization_name,
        organization_type,
        region,
        county,
        primary_contact,
        contact_email,
        contact_phone,
        created_at,
        modified_time,
        loaded_at
    from {{ source('airtable', 'organizations') }}
)

select
    organization_id,
    organization_name,
    coalesce(organization_type, 'UNKNOWN') as organization_type,
    coalesce(region, '') as region,
    coalesce(county, '') as county,
    coalesce(primary_contact, '') as primary_contact,
    coalesce(contact_email, '') as contact_email,
    coalesce(contact_phone, '') as contact_phone,
    created_at,
    modified_time,
    loaded_at,
    current_timestamp() as dbt_updated_at
from raw_orgs
where organization_id is not null
