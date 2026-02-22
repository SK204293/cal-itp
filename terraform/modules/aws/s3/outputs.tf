output "data_bucket_name" {
  description = "Raw data bucket name"
  value       = aws_s3_bucket.data_raw.id
}

output "data_bucket_arn" {
  description = "Raw data bucket ARN"
  value       = aws_s3_bucket.data_raw.arn
}

output "staged_bucket_name" {
  description = "Staged data bucket name"
  value       = aws_s3_bucket.data_staged.id
}

output "staged_bucket_arn" {
  description = "Staged data bucket ARN"
  value       = aws_s3_bucket.data_staged.arn
}

output "mwaa_dags_bucket_name" {
  description = "MWAA DAGs bucket name"
  value       = aws_s3_bucket.mwaa_dags.id
}

output "mwaa_dags_bucket_arn" {
  description = "MWAA DAGs bucket ARN"
  value       = aws_s3_bucket.mwaa_dags.arn
}

output "snowpipe_sqs_queue_url" {
  description = "SQS queue URL for Snowpipe notifications"
  value       = aws_sqs_queue.snowpipe_notifications.url
}

output "snowpipe_sqs_queue_arn" {
  description = "SQS queue ARN for Snowpipe notifications"
  value       = aws_sqs_queue.snowpipe_notifications.arn
}
