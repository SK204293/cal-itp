{{ config(
    materialized='ephemeral',
    tags=['intermediate', 'gtfs'],
) }}

with calendar as (
    select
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
        service_days
    from {{ ref('stg_gtfs_schedule__calendar') }}
)

select
    feed_key,
    service_id,
    start_date,
    end_date,
    datediff(day, start_date, end_date) + 1 as service_window_days,
    case
        when monday = 1 then 'MON'
        when tuesday = 1 then 'TUE'
        when wednesday = 1 then 'WED'
        when thursday = 1 then 'THU'
        when friday = 1 then 'FRI'
        when saturday = 1 then 'SAT'
        when sunday = 1 then 'SUN'
    end as first_service_day,
    case
        when (monday = 1 and tuesday = 1 and wednesday = 1 and thursday = 1 and friday = 1) then 'WEEKDAY'
        when (saturday = 1 and sunday = 1) then 'WEEKEND'
        when (monday = 1 and tuesday = 1 and wednesday = 1 and thursday = 1 and friday = 1 and saturday = 1 and sunday = 1) then 'ALL_DAYS'
        else 'PARTIAL'
    end as service_pattern,
    monday,
    tuesday,
    wednesday,
    thursday,
    friday,
    saturday,
    sunday,
    service_days
from calendar
