{{ config(
    materialized='table',
    schema='marts_gtfs',
    tags=['marts', 'gtfs'],
    post_hook="{{ grant_select_on_schema(database=this.database, schema=this.schema) }}"
) }}

select
    {{ dbt_utils.generate_surrogate_key(['feed_key']) }} as feed_info_key,
    feed_key,
    feed_key as feed_publisher_key,
    current_timestamp() as dbt_inserted_at,
    current_timestamp() as dbt_updated_at
from (
    select distinct feed_key
    from {{ ref('stg_gtfs_schedule__routes') }}
    where feed_key is not null
)
