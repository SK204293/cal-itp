{{ config(
    materialized='table',
    schema='marts_payments',
    cluster_by=['service_date', 'participant_id'],
    tags=['marts', 'payments'],
    post_hook="{{ grant_select_on_schema(database=this.database, schema=this.schema) }}"
) }}

with fare_capping as (
    select * from {{ ref('int_payments__fare_capping') }}
)

select
    {{ dbt_utils.generate_surrogate_key(['participant_id', 'service_date']) }} as daily_summary_key,
    participant_id,
    service_date,
    rides_count,
    daily_total_fare,
    capped_rides_count,
    daily_cap_applied,
    weekly_total_fare,
    capped_days_count,
    exceeds_daily_cap,
    case
        when daily_cap_applied = 1 then daily_total_fare
        else 0
    end as capped_amount,
    current_timestamp() as dbt_inserted_at,
    current_timestamp() as dbt_updated_at
from fare_capping
