output "expired_issues_function_arn" {
  description = "Expired issues resolver Lambda ARN"
  value       = aws_lambda_function.expired_issues_resolver.arn
}

output "data_quality_function_arn" {
  description = "Data quality alerter Lambda ARN"
  value       = aws_lambda_function.data_quality_alerter.arn
}

output "dlq_url" {
  description = "Dead letter queue URL"
  value       = aws_sqs_queue.dlq.url
}
