output "role_names" {
  description = "Created role names"
  value       = [for role in snowflake_role.main : role.name]
}
