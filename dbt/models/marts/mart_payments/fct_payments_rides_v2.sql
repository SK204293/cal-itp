{{ config(
    materialized='incremental',
    schema='marts_payments',
    cluster_by=['service_date', 'participant_id'],
    unique_id=['ride_id'],
    incremental_strategy='merge',
    tags=['marts', 'payments', 'incremental'],
    post_hook="{{ grant_select_on_schema(database=this.database, schema=this.schema) }}"
) }}

with valid_txn as (
    select * from {{ ref('int_payments__valid_transactions') }}
)

select
    {{ dbt_utils.generate_surrogate_key(['ride_id']) }} as ride_key,
    ride_id,
    participant_id,
    service_date,
    boarding_time,
    fare_amount,
    subsidy_amount,
    total_ride_cost,
    has_valid_auth,
    is_complete_ride,
    case
        when has_valid_auth = 1 and is_complete_ride = 1 then 'VALID'
        when has_valid_auth = 0 then 'UNAUTHORIZED'
        when is_complete_ride = 0 then 'INCOMPLETE'
        else 'UNKNOWN'
    end as ride_status,
    current_timestamp() as dbt_inserted_at,
    current_timestamp() as dbt_updated_at
from valid_txn

{% if is_incremental() %}
    where boarding_time >= (select max(dbt_updated_at) from {{ this }})
{% endif %}
