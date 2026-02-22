{{ config(
    materialized='view',
    tags=['staging', 'airtable'],
) }}

with raw_issues as (
    select
        issue_id,
        organization_id,
        issue_type,
        issue_description,
        severity,
        status,
        reported_date,
        resolved_date,
        resolution_notes,
        modified_time,
        loaded_at
    from {{ source('airtable', 'transit_data_quality_issues') }}
)

select
    issue_id,
    organization_id,
    coalesce(issue_type, 'UNKNOWN') as issue_type,
    issue_description,
    coalesce(severity, 'MEDIUM') as severity,
    coalesce(status, 'OPEN') as status,
    reported_date,
    resolved_date,
    coalesce(resolution_notes, '') as resolution_notes,
    modified_time,
    loaded_at,
    current_timestamp() as dbt_updated_at
from raw_issues
where issue_id is not null
