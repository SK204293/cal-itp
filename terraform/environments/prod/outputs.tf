# Root Module Outputs

output "vpc_id" {
  description = "VPC ID"
  value       = module.vpc.vpc_id
}

output "vpc_cidr" {
  description = "VPC CIDR block"
  value       = module.vpc.vpc_cidr
}

output "private_subnets" {
  description = "Private subnet IDs"
  value       = module.vpc.private_subnets
}

output "public_subnets" {
  description = "Public subnet IDs"
  value       = module.vpc.public_subnets
}

output "data_bucket_name" {
  description = "S3 data bucket name"
  value       = module.s3.data_bucket_name
}

output "data_bucket_arn" {
  description = "S3 data bucket ARN"
  value       = module.s3.data_bucket_arn
}

output "staged_bucket_name" {
  description = "S3 staged data bucket name"
  value       = module.s3.staged_bucket_name
}

output "staged_bucket_arn" {
  description = "S3 staged data bucket ARN"
  value       = module.s3.staged_bucket_arn
}

output "mwaa_dags_bucket_name" {
  description = "MWAA DAGs bucket name"
  value       = module.s3.mwaa_dags_bucket_name
}

output "mwaa_webserver_url" {
  description = "MWAA Airflow web server URL"
  value       = module.mwaa.webserver_url
}

output "mwaa_environment_arn" {
  description = "MWAA environment ARN"
  value       = module.mwaa.environment_arn
}

output "mwaa_execution_role_arn" {
  description = "MWAA execution role ARN"
  value       = module.iam.mwaa_execution_role_arn
}

output "ecs_cluster_name" {
  description = "ECS cluster name"
  value       = module.ecs.cluster_name
}

output "ecs_cluster_arn" {
  description = "ECS cluster ARN"
  value       = module.ecs.cluster_arn
}

output "kinesis_stream_names" {
  description = "Kinesis stream names"
  value       = module.kinesis.stream_names
}

output "kinesis_stream_arns" {
  description = "Kinesis stream ARNs"
  value       = module.kinesis.stream_arns
}

output "snowflake_databases" {
  description = "Snowflake database names"
  value       = module.snowflake_databases.database_names
}

output "snowflake_warehouses" {
  description = "Snowflake warehouse names"
  value       = module.snowflake_warehouses.warehouse_names
}

output "snowflake_roles" {
  description = "Snowflake role names"
  value       = module.snowflake_roles.role_names
}

output "snowflake_storage_integration_name" {
  description = "Snowflake storage integration name"
  value       = module.snowflake_storage_integration.integration_name
}

output "ecr_repository_urls" {
  description = "ECR repository URLs"
  value       = module.ecr.repository_urls
}

output "lambda_expired_issues_arn" {
  description = "Expired issues resolver Lambda ARN"
  value       = module.lambda.expired_issues_function_arn
}

output "lambda_data_quality_arn" {
  description = "Data quality alerter Lambda ARN"
  value       = module.lambda.data_quality_function_arn
}

output "mwaa_security_group_id" {
  description = "MWAA security group ID"
  value       = module.vpc.mwaa_security_group_id
}

output "ecs_security_group_id" {
  description = "ECS security group ID"
  value       = module.vpc.ecs_security_group_id
}

output "snowflake_account" {
  description = "Snowflake account identifier"
  value       = var.snowflake_account
  sensitive   = true
}

output "snowflake_region" {
  description = "Snowflake region"
  value       = var.snowflake_region
}

output "aws_account_id" {
  description = "AWS account ID"
  value       = var.aws_account_id
  sensitive   = true
}

output "environment" {
  description = "Deployment environment"
  value       = var.environment
}
