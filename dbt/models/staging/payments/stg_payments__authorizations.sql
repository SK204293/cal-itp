{{ config(
    materialized='view',
    tags=['staging', 'payments'],
) }}

with raw_authorizations as (
    select
        authorization_id,
        participant_id,
        device_id,
        authorization_amount::decimal(10, 2) as authorization_amount,
        authorization_timestamp,
        expiration_timestamp,
        status,
        loaded_at
    from {{ source('payments', 'authorizations') }}
)

select
    authorization_id,
    participant_id,
    device_id,
    authorization_amount,
    authorization_timestamp,
    expiration_timestamp,
    coalesce(status, 'PENDING') as status,
    loaded_at,
    current_timestamp() as dbt_updated_at
from raw_authorizations
where authorization_id is not null
