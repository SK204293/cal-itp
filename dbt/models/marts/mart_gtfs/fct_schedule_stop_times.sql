{{ config(
    materialized='incremental',
    schema='marts_gtfs',
    cluster_by=['service_date', 'feed_key'],
    unique_id=['feed_key', 'trip_id', 'stop_sequence'],
    incremental_strategy='merge',
    tags=['marts', 'gtfs', 'incremental'],
    post_hook="{{ grant_select_on_schema(database=this.database, schema=this.schema) }}"
) }}

with stop_times as (
    select
        feed_key,
        trip_id,
        stop_id,
        stop_sequence,
        arrival_time,
        departure_time,
        shape_dist_traveled
    from {{ ref('stg_gtfs_schedule__stop_times') }}
    {% if execute and var('incremental_lookback_days', 3) > 0 %}
        where loaded_at >= current_date() - {{ var('incremental_lookback_days') }}
    {% endif %}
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
        start_date,
        end_date
    from {{ ref('stg_gtfs_schedule__calendar') }}
)

select
    {{ dbt_utils.generate_surrogate_key(['st.feed_key', 'st.trip_id', 'st.stop_sequence']) }} as stop_time_key,
    st.feed_key,
    st.trip_id,
    t.route_id,
    t.service_id,
    st.stop_id,
    st.stop_sequence,
    st.arrival_time,
    st.departure_time,
    st.shape_dist_traveled,
    c.start_date as service_start_date,
    c.end_date as service_end_date,
    c.start_date as service_date,
    current_timestamp() as dbt_inserted_at,
    current_timestamp() as dbt_updated_at
from stop_times st
inner join trips t on st.feed_key = t.feed_key and st.trip_id = t.trip_id
left join calendar c on t.feed_key = c.feed_key and t.service_id = c.service_id

{% if is_incremental() %}
    where st.loaded_at >= (select max(dbt_updated_at) from {{ this }})
{% endif %}
