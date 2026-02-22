-- Check that feed data is fresh and recent
-- Fails if data is older than 48 hours

select
    feed_key,
    max(loaded_at) as latest_load,
    datediff(hour, max(loaded_at), current_timestamp()) as hours_since_load
from {{ source_table }}
where loaded_at is not null
group by feed_key
having datediff(hour, max(loaded_at), current_timestamp()) > 48
