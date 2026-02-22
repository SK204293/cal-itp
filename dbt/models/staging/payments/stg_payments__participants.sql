{{ config(
    materialized='view',
    tags=['staging', 'payments'],
) }}

with raw_participants as (
    select
        participant_id,
        participant_type,
        enrollment_date,
        status,
        income_level,
        loaded_at
    from {{ source('payments', 'participants') }}
)

select
    participant_id,
    coalesce(participant_type, 'UNKNOWN') as participant_type,
    enrollment_date,
    coalesce(status, 'ACTIVE') as status,
    coalesce(income_level, 'UNKNOWN') as income_level,
    loaded_at,
    current_timestamp() as dbt_updated_at
from raw_participants
where participant_id is not null
