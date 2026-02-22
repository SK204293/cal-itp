"""Secrets Manager Module"""

resource "aws_secretsmanager_secret" "snowflake_credentials" {
  name_prefix             = "calitp/snowflake-"
  recovery_window_in_days = 7

  tags = var.tags
}

resource "aws_secretsmanager_secret_version" "snowflake_credentials" {
  secret_id = aws_secretsmanager_secret.snowflake_credentials.id
  secret_string = jsonencode({
    account  = var.snowflake_account
    user     = var.snowflake_user
    password = var.snowflake_password
    warehouse = var.snowflake_warehouse
    database = var.snowflake_database
  })
}

resource "aws_secretsmanager_secret" "airtable_api_key" {
  name_prefix             = "calitp/airtable-"
  recovery_window_in_days = 7

  tags = var.tags
}

resource "aws_secretsmanager_secret_version" "airtable_api_key" {
  secret_id = aws_secretsmanager_secret.airtable_api_key.id
  secret_string = jsonencode({
    api_key = var.airtable_api_key
    base_id = var.airtable_base_id
  })
}

resource "aws_secretsmanager_secret" "littlepay_credentials" {
  name_prefix             = "calitp/littlepay-"
  recovery_window_in_days = 7

  tags = var.tags
}

resource "aws_secretsmanager_secret_version" "littlepay_credentials" {
  secret_id = aws_secretsmanager_secret.littlepay_credentials.id
  secret_string = jsonencode({
    client_id     = var.littlepay_client_id
    client_secret = var.littlepay_client_secret
    api_host      = var.littlepay_api_host
  })
}
