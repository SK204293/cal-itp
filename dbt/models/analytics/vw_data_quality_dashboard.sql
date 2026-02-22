{{ config(
    materialized='view',
    schema='analytics',
    tags=['analytics'],
    meta={'description': 'Data quality dashboard view'}
) }}

with issues as (
    select
        organization_id,
        reported_date,
        severity,
        issue_status_normalized,
        days_to_resolution,
        severity_rank
    from {{ ref('fct_transit_data_quality_issues') }}
),

issue_summary as (
    select
        organization_id,
        severity,
        issue_status_normalized,
        count(*) as issue_count,
        avg(days_to_resolution) as avg_resolution_days,
        max(days_to_resolution) as max_resolution_days
    from issues
    group by organization_id, severity, issue_status_normalized
),

feed_quality as (
    select
        feed_key,
        route_count,
        stop_count,
        trip_count,
        stop_time_count,
        shape_count
    from {{ ref('fct_daily_feed_files') }}
)

select
    i.organization_id,
    i.severity,
    i.issue_status_normalized,
    i.issue_count,
    i.avg_resolution_days,
    i.max_resolution_days,
    f.route_count,
    f.stop_count,
    f.trip_count,
    f.shape_count,
    case
        when f.trip_count = 0 or f.stop_count = 0 then 'CRITICAL'
        when f.trip_count < f.route_count then 'WARNING'
        else 'HEALTHY'
    end as feed_health_status,
    current_timestamp() as dashboard_updated_at
from issue_summary i
left join feed_quality f on 1 = 1
order by i.organization_id, i.severity
