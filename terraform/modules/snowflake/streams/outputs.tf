output "stream_names" {
  description = "Created stream names"
  value = [
    snowflake_stream.gtfs_schedules.name,
    snowflake_stream.airtable_agencies.name,
    snowflake_stream.payments_rides.name,
    snowflake_stream.gtfs_rt_vehicle_positions.name,
    snowflake_stream.gtfs_rt_trip_updates.name
  ]
}
