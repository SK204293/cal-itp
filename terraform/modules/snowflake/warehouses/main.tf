"""Snowflake Warehouses Module"""

resource "snowflake_warehouse" "main" {
  for_each = var.warehouses

  name           = upper(each.key)
  warehouse_size = each.value.size

  auto_suspend      = each.value.auto_suspend
  auto_resume       = each.value.auto_resume
  initially_suspended = each.value.initially_suspended

  # Enable query history
  statement_queued_timeout_in_seconds = 0
  statement_timeout_in_seconds        = 0

  comment = "Warehouse ${each.key}"

  tags = {
    Environment = "production"
    Owner       = "DataPlatform"
  }
}
