{{ config(
    materialized='table',
    schema='marts_gtfs_rt',
    cluster_by=['service_date', 'feed_key'],
    tags=['marts', 'gtfs_rt'],
    post_hook="{{ grant_select_on_schema(database=this.database, schema=this.schema) }}"
) }}

with trip_updates as (
    select
        feed_key,
        trip_id,
        route_id,
        update_timestamp,
        delay,
        stop_id
    from {{ ref('stg_gtfs_rt__trip_updates') }}
),

vehicle_positions as (
    select
        feed_key,
        vehicle_id,
        trip_id,
        route_id,
        vehicle_timestamp,
        stop_id
    from {{ ref('stg_gtfs_rt__vehicle_positions') }}
)

select
    {{ dbt_utils.generate_surrogate_key(['t.feed_key', 't.trip_id', 'current_date()']) }} as adherence_key,
    t.feed_key,
    t.trip_id,
    t.route_id,
    current_date() as service_date,
    count(distinct v.vehicle_id) as vehicle_count,
    avg(t.delay) as avg_delay_seconds,
    max(t.delay) as max_delay_seconds,
    min(t.delay) as min_delay_seconds,
    count(case when t.delay > 300 then 1 end) as major_delays_count,
    count(case when t.delay between 1 and 300 then 1 end) as minor_delays_count,
    count(case when t.delay <= 0 then 1 end) as on_time_stops_count,
    current_timestamp() as dbt_inserted_at,
    current_timestamp() as dbt_updated_at
from trip_updates t
left join vehicle_positions v on t.feed_key = v.feed_key
    and t.trip_id = v.trip_id
    and t.stop_id = v.stop_id
group by t.feed_key, t.trip_id, t.route_id
