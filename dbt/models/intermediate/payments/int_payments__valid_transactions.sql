{{ config(
    materialized='ephemeral',
    tags=['intermediate', 'payments'],
) }}

with rides as (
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
        ride_duration_minutes,
        fare_amount,
        subsidy_amount
    from {{ ref('stg_payments__rides') }}
),

authorizations as (
    select
        authorization_id,
        participant_id,
        device_id,
        authorization_amount,
        authorization_timestamp,
        expiration_timestamp,
        status
    from {{ ref('stg_payments__authorizations') }}
)

select
    r.ride_id,
    r.feed_key,
    r.participant_id,
    r.service_date,
    r.boarding_time,
    r.fare_amount,
    r.subsidy_amount,
    r.fare_amount + r.subsidy_amount as total_ride_cost,
    a.authorization_id,
    a.authorization_amount,
    case
        when r.boarding_time < a.expiration_timestamp
            and r.boarding_time >= a.authorization_timestamp
            and a.status = 'ACTIVE'
        then 1
        else 0
    end as has_valid_auth,
    case
        when r.boarding_time is not null
            and r.alighting_time is not null
            and r.ride_duration_minutes > 0
        then 1
        else 0
    end as is_complete_ride
from rides r
left join authorizations a on r.participant_id = a.participant_id
    and r.device_id = a.device_id
    and r.boarding_time >= a.authorization_timestamp
