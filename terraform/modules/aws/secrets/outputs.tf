output "snowflake_secret_arn" {
  description = "Snowflake credentials secret ARN"
  value       = aws_secretsmanager_secret.snowflake_credentials.arn
}

output "airtable_secret_arn" {
  description = "Airtable credentials secret ARN"
  value       = aws_secretsmanager_secret.airtable_api_key.arn
}

output "littlepay_secret_arn" {
  description = "Littlepay credentials secret ARN"
  value       = aws_secretsmanager_secret.littlepay_credentials.arn
}

output "secrets_base_arn" {
  description = "Base ARN for all secrets"
  value       = "arn:aws:secretsmanager:*:*:secret:calitp/*"
}
