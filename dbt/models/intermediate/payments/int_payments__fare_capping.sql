{{ config(
    materialized='ephemeral',
    tags=['intermediate', 'payments'],
) }}

with rides as (
    select
        ride_id,
        participant_id,
        service_date,
        fare_amount,
        fare_capped
    from {{ ref('stg_payments__rides') }}
),

daily_fare as (
    select
        participant_id,
        service_date,
        count(*) as rides_count,
        sum(fare_amount) as daily_total_fare,
        sum(case when fare_capped = true then 1 else 0 end) as capped_rides_count
    from rides
    group by participant_id, service_date
),

weekly_fare as (
    select
        participant_id,
        date_trunc('week', service_date) as week_start,
        count(distinct service_date) as service_days,
        sum(daily_total_fare) as weekly_total_fare,
        count(distinct case when capped_rides_count > 0 then service_date end) as capped_days_count
    from daily_fare
    group by participant_id, date_trunc('week', service_date)
)

select
    d.participant_id,
    d.service_date,
    d.rides_count,
    d.daily_total_fare,
    d.capped_rides_count,
    case when d.capped_rides_count > 0 then 1 else 0 end as daily_cap_applied,
    w.weekly_total_fare,
    w.capped_days_count,
    case when d.daily_total_fare > 12.00 then 1 else 0 end as exceeds_daily_cap
from daily_fare d
left join weekly_fare w on d.participant_id = w.participant_id
    and date_trunc('week', d.service_date) = w.week_start
