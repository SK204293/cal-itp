{{ config(
    materialized='view',
    schema='analytics',
    tags=['analytics'],
    meta={'description': 'Daily ridership summary for analytics'}
) }}

with rides as (
    select
        r.service_date,
        r.feed_key,
        t.route_id,
        a.agency_name,
        count(distinct r.ride_id) as total_rides,
        count(distinct r.participant_id) as unique_participants,
        sum(r.fare_amount) as total_fare_revenue,
        sum(r.subsidy_amount) as total_subsidy,
        avg(r.fare_amount) as avg_fare,
        min(r.boarding_time) as first_boarding_time,
        max(r.alighting_time) as last_alighting_time
    from {{ ref('fct_payments_rides_v2') }} r
    left join {{ ref('dim_trips') }} t on r.feed_key = t.feed_key
    left join {{ ref('dim_agencies') }} a on t.feed_key = a.feed_key and t.route_id = a.agency_id
    where r.ride_status = 'VALID'
    group by r.service_date, r.feed_key, t.route_id, a.agency_name
)

select
    service_date,
    feed_key,
    route_id,
    agency_name,
    total_rides,
    unique_participants,
    total_fare_revenue,
    total_subsidy,
    avg_fare,
    first_boarding_time,
    last_alighting_time,
    current_timestamp() as analytics_updated_at
from rides
order by service_date desc, total_rides desc
