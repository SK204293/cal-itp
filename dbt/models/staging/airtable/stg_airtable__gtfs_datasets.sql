{{ config(
    materialized='view',
    tags=['staging', 'airtable'],
) }}

with raw_datasets as (
    select
        dataset_id,
        organization_id,
        dataset_name,
        regional_feed_type,
        gtfs_feed_key,
        status,
        location_feed_type,
        modified_time,
        loaded_at
    from {{ source('airtable', 'gtfs_datasets') }}
)

select
    dataset_id,
    organization_id,
    dataset_name,
    coalesce(regional_feed_type, '') as regional_feed_type,
    coalesce(gtfs_feed_key, '') as gtfs_feed_key,
    coalesce(status, 'ACTIVE') as status,
    coalesce(location_feed_type, '') as location_feed_type,
    modified_time,
    loaded_at,
    current_timestamp() as dbt_updated_at
from raw_datasets
where dataset_id is not null
