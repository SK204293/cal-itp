{{ config(
    materialized='view',
    tags=['staging', 'payments'],
) }}

with raw_settlements as (
    select
        settlement_id,
        merchant_id,
        settlement_date,
        settlement_period_start,
        settlement_period_end,
        gross_amount::decimal(12, 2) as gross_amount,
        fees::decimal(12, 2) as fees,
        net_amount::decimal(12, 2) as net_amount,
        transaction_count::integer as transaction_count,
        status,
        loaded_at
    from {{ source('payments', 'settlements') }}
)

select
    settlement_id,
    merchant_id,
    settlement_date,
    settlement_period_start,
    settlement_period_end,
    gross_amount,
    fees,
    net_amount,
    transaction_count,
    coalesce(status, 'PENDING') as status,
    loaded_at,
    current_timestamp() as dbt_updated_at
from raw_settlements
where settlement_id is not null
