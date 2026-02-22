{{ config(
    materialized='view',
    schema='analytics',
    tags=['analytics'],
    meta={'description': 'Payment analytics view for business intelligence'}
) }}

with daily_summary as (
    select
        service_date,
        participant_id,
        rides_count,
        daily_total_fare,
        capped_amount,
        daily_cap_applied
    from {{ ref('fct_payments_daily_summary') }}
),

authorizations as (
    select
        authorization_timestamp::date as auth_date,
        count(*) as authorization_count,
        sum(authorization_amount) as total_authorized
    from {{ ref('fct_payments_authorizations') }}
    group by authorization_timestamp::date
),

settlements as (
    select
        settlement_date,
        count(*) as settlement_count,
        sum(net_amount) as total_settled,
        avg(fee_percentage) as avg_fee_pct
    from {{ ref('fct_payments_settlements') }}
    group by settlement_date
)

select
    d.service_date,
    d.participant_id,
    d.rides_count,
    d.daily_total_fare,
    d.capped_amount,
    d.daily_cap_applied,
    a.authorization_count,
    a.total_authorized,
    s.settlement_count,
    s.total_settled,
    s.avg_fee_pct,
    current_timestamp() as analytics_updated_at
from daily_summary d
left join authorizations a on d.service_date = a.auth_date
left join settlements s on d.service_date = s.settlement_date
order by d.service_date desc
