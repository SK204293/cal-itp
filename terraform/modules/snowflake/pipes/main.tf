"""Snowflake Pipes (Snowpipe) Module"""

resource "snowflake_pipe" "gtfs_schedules" {
  database  = "CALITP_RAW"
  schema    = "RAW"
  name      = "GTFS_SCHEDULES_PIPE"

  comment = "Snowpipe for GTFS schedule data"

  copy_statement = "COPY INTO GTFS_SCHEDULES FROM @s3_raw_stage/gtfs/schedules/ FILE_FORMAT=(TYPE=PARQUET) PATTERN='.*[.]parquet' AUTO_INGEST=true"

  auto_ingest = true
}

resource "snowflake_pipe" "airtable_agencies" {
  database  = "CALITP_RAW"
  schema    = "RAW"
  name      = "AIRTABLE_AGENCIES_PIPE"

  comment = "Snowpipe for Airtable agencies"

  copy_statement = "COPY INTO AIRTABLE_AGENCIES FROM @s3_raw_stage/airtable/agencies/ FILE_FORMAT=(TYPE=PARQUET) PATTERN='.*[.]parquet' AUTO_INGEST=true"

  auto_ingest = true
}

resource "snowflake_pipe" "airtable_routes" {
  database  = "CALITP_RAW"
  schema    = "RAW"
  name      = "AIRTABLE_ROUTES_PIPE"

  comment = "Snowpipe for Airtable routes"

  copy_statement = "COPY INTO AIRTABLE_ROUTES FROM @s3_raw_stage/airtable/routes/ FILE_FORMAT=(TYPE=PARQUET) PATTERN='.*[.]parquet' AUTO_INGEST=true"

  auto_ingest = true
}

resource "snowflake_pipe" "payments_rides" {
  database  = "CALITP_RAW"
  schema    = "RAW"
  name      = "PAYMENTS_RIDES_PIPE"

  comment = "Snowpipe for payment rides data"

  copy_statement = "COPY INTO PAYMENTS_RIDES FROM @s3_raw_stage/payments/rides/ FILE_FORMAT=(TYPE=PARQUET) PATTERN='.*[.]parquet' AUTO_INGEST=true"

  auto_ingest = true
}

resource "snowflake_pipe" "gtfs_rt_vehicle_positions" {
  database  = "CALITP_RAW"
  schema    = "RAW"
  name      = "GTFS_RT_VEHICLE_POSITIONS_PIPE"

  comment = "Snowpipe for GTFS realtime vehicle positions"

  copy_statement = "COPY INTO GTFS_RT_VEHICLE_POSITIONS FROM @s3_raw_stage/gtfs/realtime/vehicle-positions/ FILE_FORMAT=(TYPE=PARQUET) PATTERN='.*[.]parquet' AUTO_INGEST=true"

  auto_ingest = true
}

resource "snowflake_pipe" "gtfs_rt_trip_updates" {
  database  = "CALITP_RAW"
  schema    = "RAW"
  name      = "GTFS_RT_TRIP_UPDATES_PIPE"

  comment = "Snowpipe for GTFS realtime trip updates"

  copy_statement = "COPY INTO GTFS_RT_TRIP_UPDATES FROM @s3_raw_stage/gtfs/realtime/trip-updates/ FILE_FORMAT=(TYPE=PARQUET) PATTERN='.*[.]parquet' AUTO_INGEST=true"

  auto_ingest = true
}
