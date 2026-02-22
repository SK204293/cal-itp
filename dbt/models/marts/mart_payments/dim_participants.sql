{{ config(
    materialized='table',
    schema='marts_payments',
    cluster_by=['status'],
    tags=['marts', 'payments'],
    post_hook="{{ grant_select_on_schema(database=this.database, schema=this.schema) }}"
) }}

with participants as (
    select
        participant_id,
        participant_type,
        enrollment_date,
        status,
        income_level
    from {{ ref('stg_payments__participants') }}
)

select
    {{ dbt_utils.generate_surrogate_key(['participant_id']) }} as participant_key,
    participant_id,
    participant_type,
    enrollment_date,
    status,
    income_level,
    datediff(day, enrollment_date, current_date()) as days_enrolled,
    current_timestamp() as dbt_inserted_at,
    current_timestamp() as dbt_updated_at
from participants
