{{ config(
    materialized='view',
    tags=['staging', 'gtfs_schedule'],
) }}

with raw_stops as (
    select
        feed_key,
        stop_id,
        stop_code,
        stop_name,
        stop_desc,
        stop_lat::float as stop_lat,
        stop_lon::float as stop_lon,
        zone_id,
        stop_url,
        location_type::integer as location_type,
        parent_station,
        stop_timezone,
        wheelchair_boarding::integer as wheelchair_boarding,
        loaded_at
    from {{ source('gtfs_schedule', 'stops') }}
)

select
    feed_key,
    stop_id,
    coalesce(stop_code, '') as stop_code,
    stop_name,
    coalesce(stop_desc, '') as stop_desc,
    stop_lat,
    stop_lon,
    -- Create GEOGRAPHY point for spatial queries
    st_point(stop_lon, stop_lat) as stop_geom,
    coalesce(zone_id, '') as zone_id,
    coalesce(stop_url, '') as stop_url,
    coalesce(location_type, 0) as location_type,
    coalesce(parent_station, '') as parent_station,
    coalesce(stop_timezone, '') as stop_timezone,
    coalesce(wheelchair_boarding, 0) as wheelchair_boarding,
    loaded_at,
    current_timestamp() as dbt_updated_at
from raw_stops
