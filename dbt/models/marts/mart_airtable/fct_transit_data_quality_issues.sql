{{ config(
    materialized='table',
    schema='marts_airtable',
    cluster_by=['reported_date', 'severity'],
    tags=['marts', 'airtable'],
    post_hook="{{ grant_select_on_schema(database=this.database, schema=this.schema) }}"
) }}

with issues as (
    select
        issue_id,
        organization_id,
        issue_type,
        issue_description,
        severity,
        status,
        reported_date,
        resolved_date,
        resolution_notes
    from {{ ref('stg_airtable__transit_data_quality_issues') }}
)

select
    {{ dbt_utils.generate_surrogate_key(['issue_id']) }} as issue_key,
    issue_id,
    organization_id,
    issue_type,
    issue_description,
    severity,
    status,
    reported_date,
    resolved_date,
    resolution_notes,
    case
        when status = 'OPEN' then 'OPEN'
        when status = 'IN_PROGRESS' then 'IN_PROGRESS'
        when resolved_date is not null then 'RESOLVED'
        else 'UNKNOWN'
    end as issue_status_normalized,
    case
        when resolved_date is not null then datediff(day, reported_date, resolved_date)
        else datediff(day, reported_date, current_date())
    end as days_to_resolution,
    case
        when severity = 'CRITICAL' then 1
        when severity = 'HIGH' then 2
        when severity = 'MEDIUM' then 3
        when severity = 'LOW' then 4
        else 5
    end as severity_rank,
    current_timestamp() as dbt_inserted_at,
    current_timestamp() as dbt_updated_at
from issues
