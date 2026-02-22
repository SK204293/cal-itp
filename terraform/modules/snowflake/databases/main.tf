"""Snowflake Databases Module"""

resource "snowflake_database" "main" {
  for_each = var.databases

  name    = upper(each.key)
  comment = each.value.description

  # Data retention for time-travel
  data_retention_time_in_days = 7

  # Replication and failover configuration (if needed)
  # replication_configuration {
  #   failover_databases = ["db_id"]
  # }

  tags = {
    Environment = "production"
    Owner       = "DataPlatform"
  }
}

# Schemas within each database
resource "snowflake_schema" "main" {
  for_each = merge([
    for db_key, db_val in var.databases : {
      for schema in ["raw", "staging", "intermediate", "marts", "snapshots", "metadata"] :
        "${db_key}.${schema}" => {
          database = db_key
          schema   = schema
        }
    }
  ]...)

  database   = upper(each.value.database)
  name       = upper(each.value.schema)
  is_managed = false

  comment = "Schema ${each.value.schema} in database ${each.value.database}"

  depends_on = [snowflake_database.main]
}
