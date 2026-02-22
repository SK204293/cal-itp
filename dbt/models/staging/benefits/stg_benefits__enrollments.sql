{{ config(
    materialized='view',
    tags=['staging', 'benefits'],
) }}

with raw_enrollments as (
    select
        enrollment_id,
        participant_id,
        program_id,
        enrollment_date,
        effective_date,
        expiration_date,
        status,
        loaded_at
    from {{ source('benefits', 'enrollments') }}
)

select
    enrollment_id,
    participant_id,
    program_id,
    enrollment_date,
    effective_date,
    expiration_date,
    coalesce(status, 'ACTIVE') as status,
    loaded_at,
    current_timestamp() as dbt_updated_at
from raw_enrollments
where enrollment_id is not null
