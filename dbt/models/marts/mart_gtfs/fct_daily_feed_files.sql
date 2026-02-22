{{ config(
    materialized='table',
    schema='marts_gtfs',
    tags=['marts', 'gtfs'],
    post_hook="{{ grant_select_on_schema(database=this.database, schema=this.schema) }}"
) }}

with routes as (
    select feed_key, count(distinct route_id) as route_count
    from {{ ref('stg_gtfs_schedule__routes') }}
    group by feed_key
),

stops as (
    select feed_key, count(distinct stop_id) as stop_count
    from {{ ref('stg_gtfs_schedule__stops') }}
    group by feed_key
),

trips as (
    select feed_key, count(distinct trip_id) as trip_count
    from {{ ref('stg_gtfs_schedule__trips') }}
    group by feed_key
),

stop_times as (
    select feed_key, count(*) as stop_time_count
    from {{ ref('stg_gtfs_schedule__stop_times') }}
    group by feed_key
),

shapes as (
    select feed_key, count(distinct shape_id) as shape_count
    from {{ ref('stg_gtfs_schedule__shapes') }}
    group by feed_key
)

select
    {{ dbt_utils.generate_surrogate_key(['r.feed_key']) }} as feed_file_key,
    r.feed_key,
    r.route_count,
    s.stop_count,
    t.trip_count,
    st.stop_time_count,
    sh.shape_count,
    current_date() as feed_file_date,
    current_timestamp() as dbt_inserted_at,
    current_timestamp() as dbt_updated_at
from routes r
left join stops s on r.feed_key = s.feed_key
left join trips t on r.feed_key = t.feed_key
left join stop_times st on r.feed_key = st.feed_key
left join shapes sh on r.feed_key = sh.feed_key
