{{ config(
    materialized='incremental',
    schema='marts_gtfs_rt',
    cluster_by=['service_date', 'feed_key'],
    unique_id=['feed_key', 'vehicle_id', 'timestamp'],
    incremental_strategy='merge',
    tags=['marts', 'gtfs_rt', 'incremental'],
    post_hook="{{ grant_select_on_schema(database=this.database, schema=this.schema) }}"
) }}

with vehicle_positions as (
    select
        feed_key,
        vehicle_id,
        trip_id,
        route_id,
        latitude,
        longitude,
        vehicle_geom,
        bearing,
        odometer,
        speed,
        vehicle_timestamp,
        congestion_level,
        stop_id,
        occupancy_status,
        occupancy_percentage,
        loaded_at
    from {{ ref('stg_gtfs_rt__vehicle_positions') }}
)

select
    {{ dbt_utils.generate_surrogate_key(['feed_key', 'vehicle_id', 'vehicle_timestamp']) }} as vehicle_position_key,
    feed_key,
    vehicle_id,
    trip_id,
    route_id,
    latitude,
    longitude,
    vehicle_geom::geography as vehicle_geography,
    bearing,
    odometer,
    speed,
    vehicle_timestamp,
    current_date() as service_date,
    congestion_level,
    stop_id,
    occupancy_status,
    occupancy_percentage,
    current_timestamp() as dbt_inserted_at,
    current_timestamp() as dbt_updated_at
from vehicle_positions

{% if is_incremental() %}
    where vehicle_timestamp >= (select max(dbt_updated_at) from {{ this }})
{% endif %}
