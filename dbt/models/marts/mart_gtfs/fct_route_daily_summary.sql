{{ config(
    materialized='table',
    schema='marts_gtfs',
    cluster_by=['service_date', 'feed_key'],
    tags=['marts', 'gtfs'],
    post_hook="{{ grant_select_on_schema(database=this.database, schema=this.schema) }}"
) }}

with stop_times as (
    select
        feed_key,
        trip_id,
        stop_id,
        stop_sequence
    from {{ ref('stg_gtfs_schedule__stop_times') }}
),

trips as (
    select
        feed_key,
        trip_id,
        route_id,
        service_id
    from {{ ref('stg_gtfs_schedule__trips') }}
),

calendar as (
    select
        feed_key,
        service_id,
        start_date
    from {{ ref('stg_gtfs_schedule__calendar') }}
)

select
    {{ dbt_utils.generate_surrogate_key(['t.feed_key', 't.route_id', 'c.start_date']) }} as route_day_key,
    t.feed_key,
    t.route_id,
    c.start_date as service_date,
    count(distinct t.trip_id) as trips_count,
    count(distinct st.stop_id) as stops_count,
    count(st.stop_sequence) as total_stop_times,
    current_timestamp() as dbt_inserted_at,
    current_timestamp() as dbt_updated_at
from trips t
left join stop_times st on t.feed_key = st.feed_key and t.trip_id = st.trip_id
left join calendar c on t.feed_key = c.feed_key and t.service_id = c.service_id
group by t.feed_key, t.route_id, c.start_date
