{{ config(
    materialized='view',
    tags=['staging', 'gtfs_schedule'],
) }}

with raw_stop_times as (
    select
        feed_key,
        trip_id,
        arrival_time,
        departure_time,
        stop_id,
        stop_sequence::integer as stop_sequence,
        stop_headsign,
        pickup_type::integer as pickup_type,
        drop_off_type::integer as drop_off_type,
        continuous_pickup::integer as continuous_pickup,
        continuous_drop_off::integer as continuous_drop_off,
        shape_dist_traveled::float as shape_dist_traveled,
        timepoint::integer as timepoint,
        loaded_at
    from {{ source('gtfs_schedule', 'stop_times') }}
)

select
    feed_key,
    trip_id,
    coalesce(arrival_time, '') as arrival_time,
    coalesce(departure_time, '') as departure_time,
    stop_id,
    stop_sequence,
    coalesce(stop_headsign, '') as stop_headsign,
    coalesce(pickup_type, 0) as pickup_type,
    coalesce(drop_off_type, 0) as drop_off_type,
    coalesce(continuous_pickup, 1) as continuous_pickup,
    coalesce(continuous_drop_off, 1) as continuous_drop_off,
    coalesce(shape_dist_traveled, 0.0) as shape_dist_traveled,
    coalesce(timepoint, 0) as timepoint,
    loaded_at,
    current_timestamp() as dbt_updated_at
from raw_stop_times
