{{ config(
    materialized='table',
    schema='marts_gtfs',
    cluster_by=['feed_key', 'agency_id'],
    tags=['marts', 'gtfs'],
    post_hook="{{ grant_select_on_schema(database=this.database, schema=this.schema) }}"
) }}

with enriched_routes as (
    select * from {{ ref('int_gtfs__enriched_routes') }}
)

select
    {{ dbt_utils.generate_surrogate_key(['feed_key', 'route_id']) }} as route_key,
    feed_key,
    route_id,
    agency_id,
    agency_name,
    route_short_name,
    route_long_name,
    route_desc,
    route_type,
    route_type_description,
    route_url,
    route_color,
    route_text_color,
    agency_timezone,
    current_timestamp() as dbt_inserted_at,
    current_timestamp() as dbt_updated_at
from enriched_routes
