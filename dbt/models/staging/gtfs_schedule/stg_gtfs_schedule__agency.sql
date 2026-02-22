{{ config(
    materialized='view',
    tags=['staging', 'gtfs_schedule'],
) }}

with raw_agency as (
    select
        feed_key,
        agency_id,
        agency_name,
        agency_url,
        agency_timezone,
        agency_lang,
        agency_phone,
        agency_fare_url,
        agency_email,
        loaded_at
    from {{ source('gtfs_schedule', 'agency') }}
)

select
    feed_key,
    agency_id,
    agency_name,
    agency_url,
    agency_timezone,
    coalesce(agency_lang, 'en') as agency_lang,
    coalesce(agency_phone, '') as agency_phone,
    coalesce(agency_fare_url, '') as agency_fare_url,
    coalesce(agency_email, '') as agency_email,
    loaded_at,
    current_timestamp() as dbt_updated_at
from raw_agency
