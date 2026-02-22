{{ config(
    materialized='incremental',
    schema='marts_payments',
    cluster_by=['authorization_timestamp'],
    unique_id=['authorization_id'],
    incremental_strategy='merge',
    tags=['marts', 'payments', 'incremental'],
    post_hook="{{ grant_select_on_schema(database=this.database, schema=this.schema) }}"
) }}

with authorizations as (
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
    {{ dbt_utils.generate_surrogate_key(['authorization_id']) }} as authorization_key,
    authorization_id,
    participant_id,
    device_id,
    authorization_amount,
    authorization_timestamp,
    expiration_timestamp,
    status,
    datediff(hour, authorization_timestamp, expiration_timestamp) as authorization_valid_hours,
    case
        when current_timestamp() < expiration_timestamp and status = 'ACTIVE' then 'ACTIVE'
        when current_timestamp() >= expiration_timestamp then 'EXPIRED'
        else 'INACTIVE'
    end as current_status,
    current_timestamp() as dbt_inserted_at,
    current_timestamp() as dbt_updated_at
from authorizations

{% if is_incremental() %}
    where authorization_timestamp >= (select max(dbt_updated_at) from {{ this }})
{% endif %}
