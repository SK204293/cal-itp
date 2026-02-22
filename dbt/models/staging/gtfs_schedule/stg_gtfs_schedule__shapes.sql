{{ config(
    materialized='view',
    tags=['staging', 'gtfs_schedule'],
) }}

with raw_shapes as (
    select
        feed_key,
        shape_id,
        shape_pt_lat::float as shape_pt_lat,
        shape_pt_lon::float as shape_pt_lon,
        shape_pt_sequence::integer as shape_pt_sequence,
        shape_dist_traveled::float as shape_dist_traveled,
        loaded_at
    from {{ source('gtfs_schedule', 'shapes') }}
)

select
    feed_key,
    shape_id,
    shape_pt_lat,
    shape_pt_lon,
    shape_pt_sequence,
    coalesce(shape_dist_traveled, 0.0) as shape_dist_traveled,
    st_point(shape_pt_lon, shape_pt_lat) as shape_point_geom,
    loaded_at,
    current_timestamp() as dbt_updated_at
from raw_shapes
