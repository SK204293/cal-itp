"""Snowflake Streams (CDC) Module"""

# Stream on GTFS Schedules for change detection
resource "snowflake_stream" "gtfs_schedules" {
  database = "CALITP_RAW"
  schema   = "RAW"
  name     = "GTFS_SCHEDULES_STREAM"

  on_table = "CALITP_RAW.RAW.GTFS_SCHEDULES"
  append_only = false

  comment = "Change data capture stream for GTFS schedules"
}

# Stream on Agencies for change detection
resource "snowflake_stream" "airtable_agencies" {
  database = "CALITP_RAW"
  schema   = "RAW"
  name     = "AIRTABLE_AGENCIES_STREAM"

  on_table = "CALITP_RAW.RAW.AIRTABLE_AGENCIES"
  append_only = false

  comment = "Change data capture stream for Airtable agencies"
}

# Stream on Payments for change detection
resource "snowflake_stream" "payments_rides" {
  database = "CALITP_RAW"
  schema   = "RAW"
  name     = "PAYMENTS_RIDES_STREAM"

  on_table = "CALITP_RAW.RAW.PAYMENTS_RIDES"
  append_only = true

  comment = "Append-only change data capture stream for payment rides"
}

# Stream on GTFS Realtime Vehicle Positions
resource "snowflake_stream" "gtfs_rt_vehicle_positions" {
  database = "CALITP_RAW"
  schema   = "RAW"
  name     = "GTFS_RT_VEHICLE_POSITIONS_STREAM"

  on_table = "CALITP_RAW.RAW.GTFS_RT_VEHICLE_POSITIONS"
  append_only = true

  comment = "Append-only stream for GTFS realtime vehicle positions"
}

# Stream on GTFS Realtime Trip Updates
resource "snowflake_stream" "gtfs_rt_trip_updates" {
  database = "CALITP_RAW"
  schema   = "RAW"
  name     = "GTFS_RT_TRIP_UPDATES_STREAM"

  on_table = "CALITP_RAW.RAW.GTFS_RT_TRIP_UPDATES"
  append_only = true

  comment = "Append-only stream for GTFS realtime trip updates"
}
