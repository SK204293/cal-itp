{{ config(
    materialized='table',
    schema='marts_gtfs_rt',
    cluster_by=['service_date'],
    tags=['marts', 'gtfs_rt'],
    post_hook="{{ grant_select_on_schema(database=this.database, schema=this.schema) }}"
) }}

with alerts as (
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
    from {{ ref('stg_gtfs_rt__service_alerts') }}
)

select
    {{ dbt_utils.generate_surrogate_key(['feed_key', 'alert_id']) }} as alert_key,
    feed_key,
    alert_id,
    alert_cause,
    alert_effect,
    alert_description,
    alert_url,
    active_period_start,
    active_period_end,
    current_date() as service_date,
    route_id,
    stop_id,
    trip_id,
    case
        when current_timestamp() between active_period_start and active_period_end
        then 'ACTIVE'
        when current_timestamp() > active_period_end
        then 'EXPIRED'
        else 'SCHEDULED'
    end as alert_status,
    datediff(hour, active_period_start, active_period_end) as alert_duration_hours,
    current_timestamp() as dbt_inserted_at,
    current_timestamp() as dbt_updated_at
from alerts
