output "pipe_names" {
  description = "Created pipe names"
  value = [
    snowflake_pipe.gtfs_schedules.name,
    snowflake_pipe.airtable_agencies.name,
    snowflake_pipe.airtable_routes.name,
    snowflake_pipe.payments_rides.name,
    snowflake_pipe.gtfs_rt_vehicle_positions.name,
    snowflake_pipe.gtfs_rt_trip_updates.name
  ]
}
