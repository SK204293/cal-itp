{{ config(
    materialized='incremental',
    schema='marts_gtfs_rt',
    cluster_by=['service_date', 'feed_key'],
    unique_id=['feed_key', 'trip_id', 'timestamp'],
    incremental_strategy='merge',
    tags=['marts', 'gtfs_rt', 'incremental'],
    post_hook="{{ grant_select_on_schema(database=this.database, schema=this.schema) }}"
) }}

with trip_updates as (
    select
        feed_key,
        trip_id,
        route_id,
        schedule_relationship,
        update_timestamp,
        delay,
        arrival_time,
        departure_time,
        stop_id,
        loaded_at
    from {{ ref('stg_gtfs_rt__trip_updates') }}
)

select
    {{ dbt_utils.generate_surrogate_key(['feed_key', 'trip_id', 'update_timestamp']) }} as trip_update_key,
    feed_key,
    trip_id,
    route_id,
    schedule_relationship,
    update_timestamp,
    current_date() as service_date,
    delay,
    delay / 60.0 as delay_minutes,
    arrival_time,
    departure_time,
    stop_id,
    case
        when delay > 300 then 'MAJOR'
        when delay > 120 then 'MODERATE'
        when delay > 0 then 'MINOR'
        else 'ON_TIME'
    end as delay_category,
    current_timestamp() as dbt_inserted_at,
    current_timestamp() as dbt_updated_at
from trip_updates

{% if is_incremental() %}
    where update_timestamp >= (select max(dbt_updated_at) from {{ this }})
{% endif %}
