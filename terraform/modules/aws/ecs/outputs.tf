output "cluster_name" {
  description = "ECS cluster name"
  value       = aws_ecs_cluster.main.name
}

output "cluster_arn" {
  description = "ECS cluster ARN"
  value       = aws_ecs_cluster.main.arn
}

output "task_definition_arns" {
  description = "ECS task definition ARNs"
  value       = { for k, v in aws_ecs_task_definition.main : k => v.arn }
}

output "task_definition_families" {
  description = "ECS task definition families"
  value       = { for k, v in aws_ecs_task_definition.main : k => v.family }
}
