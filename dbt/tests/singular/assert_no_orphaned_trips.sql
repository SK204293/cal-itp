-- Test: Verify all trips have matching routes
-- Orphaned trips without routes indicate data quality issues

select t.feed_key, t.trip_id, t.route_id
from {{ ref('stg_gtfs_schedule__trips') }} t
left join {{ ref('stg_gtfs_schedule__routes') }} r
    on t.feed_key = r.feed_key and t.route_id = r.route_id
where r.feed_key is null
    and t.feed_key is not null
