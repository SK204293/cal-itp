output "repository_urls" {
  description = "ECR repository URLs"
  value       = { for k, v in aws_ecr_repository.main : k => v.repository_url }
}

output "repository_arns" {
  description = "ECR repository ARNs"
  value       = { for k, v in aws_ecr_repository.main : k => v.arn }
}

output "registry_url" {
  description = "ECR registry URL"
  value       = try(aws_ecr_repository.main[keys(aws_ecr_repository.main)[0]].registry_id, "")
}
