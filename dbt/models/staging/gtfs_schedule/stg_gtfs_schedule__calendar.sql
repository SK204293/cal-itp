{{ config(
    materialized='view',
    tags=['staging', 'gtfs_schedule'],
) }}

with raw_calendar as (
    select
        feed_key,
        service_id,
        monday::integer as monday,
        tuesday::integer as tuesday,
        wednesday::integer as wednesday,
        thursday::integer as thursday,
        friday::integer as friday,
        saturday::integer as saturday,
        sunday::integer as sunday,
        start_date,
        end_date,
        loaded_at
    from {{ source('gtfs_schedule', 'calendar') }}
)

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
    to_date(start_date, 'YYYYMMDD') as start_date,
    to_date(end_date, 'YYYYMMDD') as end_date,
    -- Calculate which days service runs
    array_construct(
        case when monday = 1 then 'MON' end,
        case when tuesday = 1 then 'TUE' end,
        case when wednesday = 1 then 'WED' end,
        case when thursday = 1 then 'THU' end,
        case when friday = 1 then 'FRI' end,
        case when saturday = 1 then 'SAT' end,
        case when sunday = 1 then 'SUN' end
    ) as service_days,
    loaded_at,
    current_timestamp() as dbt_updated_at
from raw_calendar
