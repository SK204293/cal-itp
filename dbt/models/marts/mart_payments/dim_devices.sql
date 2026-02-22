{{ config(
    materialized='table',
    schema='marts_payments',
    tags=['marts', 'payments'],
    post_hook="{{ grant_select_on_schema(database=this.database, schema=this.schema) }}"
) }}

select
    {{ dbt_utils.generate_surrogate_key(['device_id']) }} as device_key,
    device_id,
    'PAYMENT_DEVICE' as device_category,
    'ACTIVE' as device_status,
    current_timestamp() as dbt_inserted_at,
    current_timestamp() as dbt_updated_at
from (
    select distinct device_id
    from {{ ref('stg_payments__rides') }}
    where device_id is not null
)
