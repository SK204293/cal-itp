{% snapshot scd_gtfs_datasets %}
    {{
        config(
            target_schema='snapshots',
            unique_id='dataset_id',
            strategy='timestamp',
            updated_at='modified_time',
            tags=['snapshots', 'airtable']
        )
    }}

    select
        dataset_id,
        organization_id,
        dataset_name,
        regional_feed_type,
        gtfs_feed_key,
        status,
        location_feed_type,
        modified_time
    from {{ source('airtable', 'gtfs_datasets') }}

{% endsnapshot %}
