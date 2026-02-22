{{ config(
    materialized='view',
    tags=['staging', 'gtfs_schedule'],
) }}

with raw_routes as (
    select
        feed_key,
        route_id,
        agency_id,
        route_short_name,
        route_long_name,
        route_desc,
        route_type::integer as route_type,
        route_url,
        route_color,
        route_text_color,
        loaded_at
    from {{ source('gtfs_schedule', 'routes') }}
    where true
        -- Filter out deleted records if available
        and (deleted_at is null or deleted_at = '')
)

select
    feed_key,
    route_id,
    agency_id,
    route_short_name,
    route_long_name,
    route_desc,
    route_type,
    route_url,
    coalesce(route_color, '') as route_color,
    coalesce(route_text_color, '') as route_text_color,
    loaded_at,
    current_timestamp() as dbt_updated_at
from raw_routes
