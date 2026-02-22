{{ config(
    materialized='ephemeral',
    tags=['intermediate', 'gtfs'],
) }}

with trips as (
    select
        feed_key,
        trip_id,
        route_id,
        service_id
    from {{ ref('stg_gtfs_schedule__trips') }}
),

stop_times as (
    select
        feed_key,
        trip_id,
        stop_id,
        stop_sequence,
        arrival_time,
        departure_time,
        shape_dist_traveled
    from {{ ref('stg_gtfs_schedule__stop_times') }}
),

stops as (
    select
        feed_key,
        stop_id,
        stop_name,
        stop_lat,
        stop_lon,
        stop_geom
    from {{ ref('stg_gtfs_schedule__stops') }}
)

select
    t.feed_key,
    t.trip_id,
    t.route_id,
    t.service_id,
    st.stop_sequence,
    st.stop_id,
    s.stop_name,
    s.stop_lat,
    s.stop_lon,
    s.stop_geom,
    st.arrival_time,
    st.departure_time,
    st.shape_dist_traveled,
    row_number() over (partition by t.feed_key, t.trip_id order by st.stop_sequence) as sequence_number
from trips t
inner join stop_times st on t.feed_key = st.feed_key and t.trip_id = st.trip_id
left join stops s on st.feed_key = s.feed_key and st.stop_id = s.stop_id
