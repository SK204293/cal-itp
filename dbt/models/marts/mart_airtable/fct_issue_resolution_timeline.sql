{{ config(
    materialized='table',
    schema='marts_airtable',
    cluster_by=['reported_date'],
    tags=['marts', 'airtable'],
    post_hook="{{ grant_select_on_schema(database=this.database, schema=this.schema) }}"
) }}

with issues as (
    select
        issue_id,
        organization_id,
        severity,
        reported_date,
        resolved_date
    from {{ ref('stg_airtable__transit_data_quality_issues') }}
)

select
    {{ dbt_utils.generate_surrogate_key(['issue_id', 'reported_date']) }} as timeline_key,
    issue_id,
    organization_id,
    reported_date,
    resolved_date,
    severity,
    case when resolved_date is null then 1 else 0 end as is_open,
    case
        when resolved_date is not null then datediff(day, reported_date, resolved_date)
        else datediff(day, reported_date, current_date())
    end as days_open,
    case
        when resolved_date is not null and datediff(day, reported_date, resolved_date) <= 7 then 'FAST'
        when resolved_date is not null and datediff(day, reported_date, resolved_date) <= 30 then 'NORMAL'
        when resolved_date is not null then 'SLOW'
        else 'UNRESOLVED'
    end as resolution_speed,
    current_timestamp() as dbt_inserted_at,
    current_timestamp() as dbt_updated_at
from issues
