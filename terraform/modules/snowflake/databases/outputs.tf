output "database_names" {
  description = "Created database names"
  value       = [for db in snowflake_database.main : db.name]
}

output "schema_names" {
  description = "Created schema names"
  value       = [for schema in snowflake_schema.main : "${schema.database}.${schema.name}"]
}
