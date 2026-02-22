{{ config(
    materialized='view',
    tags=['staging', 'gtfs_schedule'],
) }}

with raw_trips as (
    select
        feed_key,
        route_id,
        service_id,
        trip_id,
        trip_headsign,
        trip_short_name,
        direction_id::integer as direction_id,
        block_id,
        shape_id,
        wheelchair_accessible::integer as wheelchair_accessible,
        bikes_allowed::integer as bikes_allowed,
        loaded_at
    from {{ source('gtfs_schedule', 'trips') }}
)

select
    feed_key,
    route_id,
    service_id,
    trip_id,
    coalesce(trip_headsign, '') as trip_headsign,
    coalesce(trip_short_name, '') as trip_short_name,
    coalesce(direction_id, 0) as direction_id,
    coalesce(block_id, '') as block_id,
    coalesce(shape_id, '') as shape_id,
    coalesce(wheelchair_accessible, 0) as wheelchair_accessible,
    coalesce(bikes_allowed, 0) as bikes_allowed,
    loaded_at,
    current_timestamp() as dbt_updated_at
from raw_trips
