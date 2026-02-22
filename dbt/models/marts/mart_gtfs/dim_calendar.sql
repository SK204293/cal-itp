{{ config(
    materialized='table',
    schema='marts_gtfs',
    tags=['marts', 'gtfs'],
    post_hook="{{ grant_select_on_schema(database=this.database, schema=this.schema) }}"
) }}

with calendar as (
    select
        feed_key,
        service_id,
        monday,
        tuesday,
        wednesday,
        thursday,
        friday,
        saturday,
        sunday,
        start_date,
        end_date,
        service_days
    from {{ ref('stg_gtfs_schedule__calendar') }}
)

select
    {{ dbt_utils.generate_surrogate_key(['feed_key', 'service_id']) }} as calendar_key,
    feed_key,
    service_id,
    start_date,
    end_date,
    monday,
    tuesday,
    wednesday,
    thursday,
    friday,
    saturday,
    sunday,
    case
        when monday = 1 and tuesday = 1 and wednesday = 1 and thursday = 1 and friday = 1
            and saturday = 0 and sunday = 0
        then 'WEEKDAY'
        when monday = 0 and tuesday = 0 and wednesday = 0 and thursday = 0 and friday = 0
            and saturday = 1 and sunday = 1
        then 'WEEKEND'
        when monday = 1 and tuesday = 1 and wednesday = 1 and thursday = 1 and friday = 1
            and saturday = 1 and sunday = 1
        then 'ALL_DAYS'
        else 'CUSTOM'
    end as service_pattern,
    datediff(day, start_date, end_date) + 1 as service_window_days,
    current_timestamp() as dbt_inserted_at,
    current_timestamp() as dbt_updated_at
from calendar
