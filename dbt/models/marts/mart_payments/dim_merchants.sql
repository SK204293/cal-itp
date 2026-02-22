{{ config(
    materialized='table',
    schema='marts_payments',
    tags=['marts', 'payments'],
    post_hook="{{ grant_select_on_schema(database=this.database, schema=this.schema) }}"
) }}

select
    {{ dbt_utils.generate_surrogate_key(['merchant_id']) }} as merchant_key,
    merchant_id,
    'MERCHANT' as merchant_type,
    'ACTIVE' as merchant_status,
    current_timestamp() as dbt_inserted_at,
    current_timestamp() as dbt_updated_at
from (
    select distinct merchant_id
    from {{ ref('stg_payments__settlements') }}
    where merchant_id is not null
)
