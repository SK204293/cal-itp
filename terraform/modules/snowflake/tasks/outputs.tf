output "task_names" {
  description = "Created task names"
  value = [
    snowflake_task.cleanup_snapshots.name,
    snowflake_task.reclaim_storage.name,
    snowflake_task.analyze_tables.name,
    snowflake_task.refresh_external_tables.name
  ]
}
