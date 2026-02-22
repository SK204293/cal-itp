{{ config(
    materialized='ephemeral',
    tags=['intermediate', 'gtfs'],
) }}

with feeds as (
    select distinct
        feed_key,
        max(loaded_at) over (partition by feed_key) as latest_load,
        current_date() as evaluation_date
    from {{ ref('stg_gtfs_schedule__routes') }}
)

select
    feed_key,
    latest_load,
    evaluation_date,
    datediff(day, latest_load::date, evaluation_date) as days_since_update
from feeds
where datediff(day, latest_load::date, evaluation_date) <= 30
    and feed_key is not null
