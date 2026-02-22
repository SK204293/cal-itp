{{ config(
    materialized='table',
    schema='marts_gtfs',
    tags=['marts', 'gtfs'],
    post_hook="{{ grant_select_on_schema(database=this.database, schema=this.schema) }}"
) }}

with shapes as (
    select
        feed_key,
        shape_id,
        shape_pt_lat,
        shape_pt_lon,
        shape_pt_sequence,
        shape_dist_traveled,
        shape_point_geom
    from {{ ref('stg_gtfs_schedule__shapes') }}
)

select
    {{ dbt_utils.generate_surrogate_key(['feed_key', 'shape_id', 'shape_pt_sequence']) }} as shape_point_key,
    feed_key,
    shape_id,
    shape_pt_sequence,
    shape_pt_lat,
    shape_pt_lon,
    shape_point_geom::geography as shape_point_geography,
    shape_dist_traveled,
    current_timestamp() as dbt_inserted_at,
    current_timestamp() as dbt_updated_at
from shapes
