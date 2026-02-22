{{ config(
    materialized='table',
    schema='marts_payments',
    cluster_by=['settlement_date'],
    tags=['marts', 'payments'],
    post_hook="{{ grant_select_on_schema(database=this.database, schema=this.schema) }}"
) }}

with settlements as (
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
        status
    from {{ ref('stg_payments__settlements') }}
)

select
    {{ dbt_utils.generate_surrogate_key(['settlement_id']) }} as settlement_key,
    settlement_id,
    merchant_id,
    settlement_date,
    settlement_period_start,
    settlement_period_end,
    datediff(day, settlement_period_start, settlement_period_end) + 1 as settlement_period_days,
    gross_amount,
    fees,
    net_amount,
    (fees / gross_amount * 100) as fee_percentage,
    transaction_count,
    case when transaction_count > 0 then net_amount / transaction_count else 0 end as avg_net_per_transaction,
    status,
    current_timestamp() as dbt_inserted_at,
    current_timestamp() as dbt_updated_at
from settlements
