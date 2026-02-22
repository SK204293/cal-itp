{{ config(
    materialized='table',
    schema='marts_airtable',
    cluster_by=['organization_id'],
    tags=['marts', 'airtable'],
    post_hook="{{ grant_select_on_schema(database=this.database, schema=this.schema) }}"
) }}

with organizations as (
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
        modified_time
    from {{ ref('stg_airtable__organizations') }}
)

select
    {{ dbt_utils.generate_surrogate_key(['organization_id']) }} as organization_key,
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
    row_number() over (partition by organization_id order by modified_time desc) as scd_version,
    case
        when row_number() over (partition by organization_id order by modified_time desc) = 1
        then true
        else false
    end as scd_is_current,
    modified_time as scd_effective_date,
    null as scd_end_date,
    current_timestamp() as dbt_inserted_at,
    current_timestamp() as dbt_updated_at
from organizations
