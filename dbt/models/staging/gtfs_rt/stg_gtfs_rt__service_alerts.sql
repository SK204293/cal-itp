{{ config(
    materialized='view',
    tags=['staging', 'gtfs_rt'],
) }}

with raw_alerts as (
    select
        feed_key,
        alert_id,
        alert_cause,
        alert_effect,
        alert_description,
        alert_url,
        active_period_start,
        active_period_end,
        route_id,
        stop_id,
        trip_id,
        loaded_at
    from {{ source('gtfs_rt', 'service_alerts') }}
)

select
    feed_key,
    alert_id,
    coalesce(alert_cause, '') as alert_cause,
    coalesce(alert_effect, '') as alert_effect,
    coalesce(alert_description, '') as alert_description,
    coalesce(alert_url, '') as alert_url,
    active_period_start,
    active_period_end,
    coalesce(route_id, '') as route_id,
    coalesce(stop_id, '') as stop_id,
    coalesce(trip_id, '') as trip_id,
    loaded_at,
    current_timestamp() as dbt_updated_at
from raw_alerts
