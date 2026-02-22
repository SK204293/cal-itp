{{ config(
    materialized='ephemeral',
    tags=['intermediate', 'airtable'],
) }}

with datasets as (
    select
        dataset_id,
        organization_id,
        dataset_name,
        regional_feed_type,
        gtfs_feed_key,
        status
    from {{ ref('stg_airtable__gtfs_datasets') }}
),

organizations as (
    select
        organization_id,
        organization_name,
        organization_type,
        region,
        county
    from {{ ref('stg_airtable__organizations') }}
),

services as (
    select
        service_id,
        organization_id,
        service_name,
        service_type
    from {{ ref('stg_airtable__services') }}
)

select
    d.dataset_id,
    d.dataset_name,
    d.organization_id,
    o.organization_name,
    o.organization_type,
    o.region,
    o.county,
    d.regional_feed_type,
    d.gtfs_feed_key,
    d.status,
    count(distinct s.service_id) as service_count
from datasets d
left join organizations o on d.organization_id = o.organization_id
left join services s on o.organization_id = s.organization_id
group by
    d.dataset_id,
    d.dataset_name,
    d.organization_id,
    o.organization_name,
    o.organization_type,
    o.region,
    o.county,
    d.regional_feed_type,
    d.gtfs_feed_key,
    d.status
