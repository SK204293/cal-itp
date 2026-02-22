{{ config(
    materialized='view',
    tags=['staging', 'gtfs_rt'],
) }}

with raw_tu as (
    select
        feed_key,
        trip_id,
        route_id,
        schedule_relationship,
        timestamp as update_timestamp,
        delay::integer as delay,
        arrival_time,
        departure_time,
        stop_id,
        loaded_at
    from {{ source('gtfs_rt', 'trip_updates') }}
)

select
    feed_key,
    trip_id,
    coalesce(route_id, '') as route_id,
    coalesce(schedule_relationship, '') as schedule_relationship,
    update_timestamp,
    coalesce(delay, 0) as delay,
    arrival_time,
    departure_time,
    coalesce(stop_id, '') as stop_id,
    loaded_at,
    current_timestamp() as dbt_updated_at
from raw_tu
