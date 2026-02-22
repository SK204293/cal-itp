{{ config(
    materialized='ephemeral',
    tags=['intermediate', 'gtfs'],
) }}

with routes as (
    select
        feed_key,
        route_id,
        agency_id,
        route_short_name,
        route_long_name,
        route_desc,
        route_type,
        route_url,
        route_color,
        route_text_color
    from {{ ref('stg_gtfs_schedule__routes') }}
),

agencies as (
    select
        feed_key,
        agency_id,
        agency_name,
        agency_timezone
    from {{ ref('stg_gtfs_schedule__agency') }}
),

route_types as (
    select
        route_type_code,
        route_type_description
    from {{ ref('gtfs_route_types') }}
)

select
    r.feed_key,
    r.route_id,
    r.agency_id,
    a.agency_name,
    r.route_short_name,
    r.route_long_name,
    r.route_desc,
    r.route_type,
    rt.route_type_description,
    r.route_url,
    r.route_color,
    r.route_text_color,
    a.agency_timezone
from routes r
left join agencies a on r.feed_key = a.feed_key and r.agency_id = a.agency_id
left join route_types rt on r.route_type = rt.route_type_code
