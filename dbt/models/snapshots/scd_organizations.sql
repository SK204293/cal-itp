{% snapshot scd_organizations %}
    {{
        config(
            target_schema='snapshots',
            unique_id='organization_id',
            strategy='timestamp',
            updated_at='modified_time',
            tags=['snapshots', 'airtable']
        )
    }}

    select
        organization_id,
        organization_name,
        organization_type,
        region,
        county,
        primary_contact,
        contact_email,
        contact_phone,
        created_at,
        modified_time
    from {{ source('airtable', 'organizations') }}

{% endsnapshot %}
