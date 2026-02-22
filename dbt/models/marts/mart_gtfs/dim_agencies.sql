{{ config(
    materialized='table',
    schema='marts_gtfs',
    cluster_by=['feed_key'],
    tags=['marts', 'gtfs'],
    post_hook="{{ grant_select_on_schema(database=this.database, schema=this.schema) }}"
) }}

with agencies as (
    select
        feed_key,
        agency_id,
        agency_name,
        agency_url,
        agency_timezone,
        agency_lang,
        agency_phone,
        agency_fare_url,
        agency_email
    from {{ ref('stg_gtfs_schedule__agency') }}
)

select
    {{ dbt_utils.generate_surrogate_key(['feed_key', 'agency_id']) }} as agency_key,
    feed_key,
    agency_id,
    agency_name,
    agency_url,
    agency_timezone,
    agency_lang,
    agency_phone,
    agency_fare_url,
    agency_email,
    current_timestamp() as dbt_inserted_at,
    current_timestamp() as dbt_updated_at
from agencies
