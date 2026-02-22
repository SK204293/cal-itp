{{ config(
    materialized='table',
    schema='marts_gtfs',
    cluster_by=['feed_key'],
    tags=['marts', 'gtfs'],
    post_hook="{{ grant_select_on_schema(database=this.database, schema=this.schema) }}"
) }}

with stops as (
    select
        feed_key,
        stop_id,
        stop_code,
        stop_name,
        stop_desc,
        stop_lat,
        stop_lon,
        stop_geom,
        zone_id,
        stop_url,
        location_type,
        parent_station,
        stop_timezone,
        wheelchair_boarding
    from {{ ref('stg_gtfs_schedule__stops') }}
)

select
    {{ dbt_utils.generate_surrogate_key(['feed_key', 'stop_id']) }} as stop_key,
    feed_key,
    stop_id,
    stop_code,
    stop_name,
    stop_desc,
    stop_lat,
    stop_lon,
    stop_geom::geography as stop_geography,
    zone_id,
    stop_url,
    location_type,
    parent_station,
    stop_timezone,
    wheelchair_boarding,
    current_timestamp() as dbt_inserted_at,
    current_timestamp() as dbt_updated_at
from stops
