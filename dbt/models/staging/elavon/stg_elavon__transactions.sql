{{ config(
    materialized='view',
    tags=['staging', 'elavon'],
) }}

with raw_transactions as (
    select
        transaction_id,
        terminal_id,
        merchant_id,
        batch_id,
        transaction_type,
        transaction_timestamp,
        amount::decimal(10, 2) as amount,
        currency_code,
        status,
        authorization_code,
        response_code,
        response_text,
        loaded_at
    from {{ source('elavon', 'transactions') }}
)

select
    transaction_id,
    terminal_id,
    merchant_id,
    coalesce(batch_id, '') as batch_id,
    transaction_type,
    transaction_timestamp,
    amount,
    coalesce(currency_code, 'USD') as currency_code,
    coalesce(status, 'PENDING') as status,
    coalesce(authorization_code, '') as authorization_code,
    coalesce(response_code, '') as response_code,
    coalesce(response_text, '') as response_text,
    loaded_at,
    current_timestamp() as dbt_updated_at
from raw_transactions
where transaction_id is not null
