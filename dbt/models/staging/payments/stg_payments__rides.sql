{{ config(
    materialized='view',
    tags=['staging', 'payments'],
) }}

with raw_rides as (
    select
        ride_id,
        feed_key,
        trip_id,
        route_id,
        device_id,
        participant_id,
        transaction_id,
        service_date,
        boarding_time,
        alighting_time,
        ride_duration_minutes::integer as ride_duration_minutes,
        stop_id_boarded,
        stop_id_alighted,
        fare_amount::decimal(10, 2) as fare_amount,
        fare_capped,
        subsidy_amount::decimal(10, 2) as subsidy_amount,
        loaded_at
    from {{ source('payments', 'rides') }}
)

select
    ride_id,
    feed_key,
    coalesce(trip_id, '') as trip_id,
    coalesce(route_id, '') as route_id,
    device_id,
    participant_id,
    coalesce(transaction_id, '') as transaction_id,
    service_date,
    boarding_time,
    alighting_time,
    coalesce(ride_duration_minutes, 0) as ride_duration_minutes,
    coalesce(stop_id_boarded, '') as stop_id_boarded,
    coalesce(stop_id_alighted, '') as stop_id_alighted,
    coalesce(fare_amount, 0.00) as fare_amount,
    coalesce(fare_capped, false) as fare_capped,
    coalesce(subsidy_amount, 0.00) as subsidy_amount,
    loaded_at,
    current_timestamp() as dbt_updated_at
from raw_rides
where ride_id is not null
