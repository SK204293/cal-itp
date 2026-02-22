output "integration_name" {
  description = "Storage integration name"
  value       = snowflake_storage_integration.s3.name
}

output "stage_name" {
  description = "External stage name"
  value       = snowflake_stage.s3_raw.name
}
