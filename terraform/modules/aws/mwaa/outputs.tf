output "environment_arn" {
  description = "MWAA environment ARN"
  value       = aws_mwaa_environment.main.arn
}

output "environment_id" {
  description = "MWAA environment ID"
  value       = aws_mwaa_environment.main.id
}

output "webserver_url" {
  description = "MWAA Airflow webserver URL"
  value       = aws_mwaa_environment.main.webserver_url
}

output "service_role_arn" {
  description = "MWAA service role ARN"
  value       = aws_mwaa_environment.main.service_role_arn
}
