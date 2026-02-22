{{ config(
    materialized='view',
    tags=['staging', 'gtfs_rt'],
) }}

with raw_vp as (
    select
        feed_key,
        vehicle_id,
        trip_id,
        route_id,
        latitude::float as latitude,
        longitude::float as longitude,
        bearing::float as bearing,
        odometer::float as odometer,
        speed::float as speed,
        timestamp as vehicle_timestamp,
        congestion_level::integer as congestion_level,
        stop_id,
        occupancy_status::integer as occupancy_status,
        occupancy_percentage::integer as occupancy_percentage,
        loaded_at
    from {{ source('gtfs_rt', 'vehicle_positions') }}
)

select
    feed_key,
    vehicle_id,
    coalesce(trip_id, '') as trip_id,
    coalesce(route_id, '') as route_id,
    latitude,
    longitude,
    st_point(longitude, latitude) as vehicle_geom,
    coalesce(bearing, 0.0) as bearing,
    coalesce(odometer, 0.0) as odometer,
    coalesce(speed, 0.0) as speed,
    vehicle_timestamp,
    coalesce(congestion_level, 0) as congestion_level,
    coalesce(stop_id, '') as stop_id,
    coalesce(occupancy_status, 0) as occupancy_status,
    coalesce(occupancy_percentage, 0) as occupancy_percentage,
    loaded_at,
    current_timestamp() as dbt_updated_at
from raw_vp
where latitude is not null
    and longitude is not null
