output "warehouse_names" {
  description = "Created warehouse names"
  value       = [for wh in snowflake_warehouse.main : wh.name]
}
