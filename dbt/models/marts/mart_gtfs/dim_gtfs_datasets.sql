{{ config(
    materialized='table',
    schema='marts_gtfs',
    cluster_by=['regional_feed_type'],
    tags=['marts', 'gtfs'],
    post_hook="{{ grant_select_on_schema(database=this.database, schema=this.schema) }}"
) }}

with datasets as (
    select * from {{ ref('int_airtable__enriched_datasets') }}
)

select
    {{ dbt_utils.generate_surrogate_key(['dataset_id']) }} as dataset_key,
    dataset_id,
    dataset_name,
    organization_id,
    organization_name,
    organization_type,
    region,
    county,
    regional_feed_type,
    gtfs_feed_key,
    status,
    service_count,
    current_timestamp() as dbt_inserted_at,
    current_timestamp() as dbt_updated_at
from datasets
