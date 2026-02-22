{{ config(
    materialized='table',
    schema='marts_gtfs',
    cluster_by=['feed_key', 'route_id'],
    tags=['marts', 'gtfs'],
    post_hook="{{ grant_select_on_schema(database=this.database, schema=this.schema) }}"
) }}

with trips as (
    select
        feed_key,
        trip_id,
        route_id,
        service_id,
        trip_headsign,
        trip_short_name,
        direction_id,
        block_id,
        shape_id,
        wheelchair_accessible,
        bikes_allowed
    from {{ ref('stg_gtfs_schedule__trips') }}
)

select
    {{ dbt_utils.generate_surrogate_key(['feed_key', 'trip_id']) }} as trip_key,
    feed_key,
    trip_id,
    route_id,
    service_id,
    trip_headsign,
    trip_short_name,
    direction_id,
    block_id,
    shape_id,
    wheelchair_accessible,
    bikes_allowed,
    current_timestamp() as dbt_inserted_at,
    current_timestamp() as dbt_updated_at
from trips
