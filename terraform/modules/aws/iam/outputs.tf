output "mwaa_execution_role_arn" {
  description = "MWAA execution role ARN"
  value       = aws_iam_role.mwaa_execution.arn
}

output "mwaa_execution_role_name" {
  description = "MWAA execution role name"
  value       = aws_iam_role.mwaa_execution.name
}

output "ecs_task_role_arn" {
  description = "ECS task role ARN"
  value       = aws_iam_role.ecs_task.arn
}

output "ecs_task_role_name" {
  description = "ECS task role name"
  value       = aws_iam_role.ecs_task.name
}

output "ecs_execution_role_arn" {
  description = "ECS task execution role ARN"
  value       = aws_iam_role.ecs_task_execution.arn
}

output "ecs_execution_role_name" {
  description = "ECS task execution role name"
  value       = aws_iam_role.ecs_task_execution.name
}

output "kinesis_firehose_role_arn" {
  description = "Kinesis Firehose role ARN"
  value       = aws_iam_role.kinesis_firehose.arn
}

output "kinesis_firehose_role_name" {
  description = "Kinesis Firehose role name"
  value       = aws_iam_role.kinesis_firehose.name
}

output "lambda_execution_role_arn" {
  description = "Lambda execution role ARN"
  value       = aws_iam_role.lambda_execution.arn
}

output "lambda_execution_role_name" {
  description = "Lambda execution role name"
  value       = aws_iam_role.lambda_execution.name
}

output "snowflake_s3_role_arn" {
  description = "Snowflake S3 access role ARN"
  value       = aws_iam_role.snowflake_s3.arn
}

output "snowflake_s3_role_name" {
  description = "Snowflake S3 access role name"
  value       = aws_iam_role.snowflake_s3.name
}
