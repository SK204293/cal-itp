-- Test: Verify payment reconciliation between rides and settlements
-- Checks that ride totals match settlement amounts within tolerance

with daily_rides as (
    select
        service_date,
        sum(fare_amount) as total_rides_fare,
        count(*) as rides_count
    from {{ ref('fct_payments_rides_v2') }}
    where ride_status = 'VALID'
    group by service_date
),

daily_settlements as (
    select
        settlement_date,
        sum(net_amount) as total_settlement,
        count(*) as settlement_count
    from {{ ref('fct_payments_settlements') }}
    group by settlement_date
)

select
    r.service_date,
    r.total_rides_fare,
    s.total_settlement,
    abs(r.total_rides_fare - s.total_settlement) as variance,
    abs(r.total_rides_fare - s.total_settlement) / nullif(r.total_rides_fare, 0) as variance_pct
from daily_rides r
left join daily_settlements s on r.service_date = s.settlement_date
where abs(r.total_rides_fare - coalesce(s.total_settlement, 0))
    / nullif(r.total_rides_fare, 0) > 0.05
