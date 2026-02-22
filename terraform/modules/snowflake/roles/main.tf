"""Snowflake RBAC Roles Module"""

resource "snowflake_role" "main" {
  for_each = var.roles

  name    = upper(each.key)
  comment = each.value.description
}

# Grant warehouse access
resource "snowflake_role_grants" "warehouse" {
  for_each = snowflake_role.main

  role_name          = each.value.name
  granted_on_type    = "WAREHOUSE"
  granted_on_name    = "COMPUTE"

  privileges = ["USAGE", "OPERATE", "MONITOR"]

  depends_on = [snowflake_role.main]
}

# Grant database access
resource "snowflake_role_grants" "database" {
  for_each = snowflake_role.main

  role_name       = each.value.name
  granted_on_type = "DATABASE"
  granted_on_name = "CALITP_RAW"

  privileges = ["USAGE", "CREATE SCHEMA"]

  depends_on = [snowflake_role.main]
}

# Grant schema access
resource "snowflake_role_grants" "schema" {
  for_each = snowflake_role.main

  role_name       = each.value.name
  granted_on_type = "SCHEMA"
  granted_on_name = "CALITP_RAW.RAW"

  privileges = ["USAGE", "CREATE TABLE", "MONITOR"]

  depends_on = [snowflake_role.main]
}
