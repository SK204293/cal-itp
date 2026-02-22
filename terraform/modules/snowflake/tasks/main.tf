"""Snowflake Tasks Module

Scheduled tasks for automated data processing and maintenance.
"""

# Cleanup old snapshots
resource "snowflake_task" "cleanup_snapshots" {
  database  = "CALITP_RAW"
  schema    = "RAW"
  name      = "CLEANUP_SNAPSHOTS_TASK"

  warehouse = "MAINTENANCE"
  schedule  = "USING CRON 0 2 * * SUN America/Los_Angeles"
  enabled   = true

  sql_statement = <<-EOT
    DELETE FROM CALITP_RAW.SNAPSHOTS.ORGANIZATIONS_SNAPSHOT
    WHERE dbt_valid_to < CURRENT_TIMESTAMP - INTERVAL '365 days';
  EOT

  comment = "Cleanup old snapshot records"
}

# Reclaim storage
resource "snowflake_task" "reclaim_storage" {
  database  = "CALITP_RAW"
  schema    = "RAW"
  name      = "RECLAIM_STORAGE_TASK"

  warehouse = "MAINTENANCE"
  schedule  = "USING CRON 0 3 * * SUN America/Los_Angeles"
  enabled   = true

  sql_statement = <<-EOT
    ALTER WAREHOUSE COMPUTE SET MIN_DATA_RETENTION_TIME_IN_DAYS = 1;
  EOT

  comment = "Reclaim storage by updating retention policy"
  after = [snowflake_task.cleanup_snapshots.name]
}

# Analyze large tables
resource "snowflake_task" "analyze_tables" {
  database  = "CALITP_RAW"
  schema    = "RAW"
  name      = "ANALYZE_TABLES_TASK"

  warehouse = "MAINTENANCE"
  schedule  = "USING CRON 0 4 * * SUN America/Los_Angeles"
  enabled   = true

  sql_statement = <<-EOT
    ANALYZE TABLE GTFS_SCHEDULES;
    ANALYZE TABLE AIRTABLE_AGENCIES;
    ANALYZE TABLE PAYMENTS_RIDES;
  EOT

  comment = "Analyze table statistics for query optimization"
  after = [snowflake_task.reclaim_storage.name]
}

# Refresh external tables
resource "snowflake_task" "refresh_external_tables" {
  database  = "CALITP_RAW"
  schema    = "RAW"
  name      = "REFRESH_EXTERNAL_TABLES_TASK"

  warehouse = "COMPUTE"
  schedule  = "USING CRON 0 1 * * * America/Los_Angeles"
  enabled   = true

  sql_statement = <<-EOT
    ALTER ICEBERG TABLE IF EXISTS GTFS_SCHEDULES REFRESH;
  EOT

  comment = "Refresh external table metadata"
}
