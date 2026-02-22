"""Lambda Functions Module"""

# Expired Issues Resolver Lambda
resource "aws_lambda_function" "expired_issues_resolver" {
  filename      = "lambda_expired_issues.zip"
  function_name = "calitp-expired-issues-resolver"
  role          = var.lambda_role_arn
  handler       = "index.handler"
  runtime       = "python3.11"
  timeout       = 300

  vpc_config {
    subnet_ids         = var.private_subnets
    security_group_ids = [aws_security_group.lambda.id]
  }

  environment {
    variables = {
      AIRTABLE_BASE_ID = var.airtable_base_id
      SECRETS_ARN      = var.secrets_arn
    }
  }

  tags = var.tags

  lifecycle {
    ignore_changes = [filename, source_code_hash]
  }
}

# Data Quality Alerter Lambda
resource "aws_lambda_function" "data_quality_alerter" {
  filename      = "lambda_data_quality.zip"
  function_name = "calitp-data-quality-alerter"
  role          = var.lambda_role_arn
  handler       = "index.handler"
  runtime       = "python3.11"
  timeout       = 300

  vpc_config {
    subnet_ids         = var.private_subnets
    security_group_ids = [aws_security_group.lambda.id]
  }

  environment {
    variables = {
      SNOWFLAKE_ACCOUNT = var.snowflake_account
      SECRETS_ARN       = var.secrets_arn
      SLACK_WEBHOOK_URL = var.slack_webhook_url
    }
  }

  tags = var.tags

  lifecycle {
    ignore_changes = [filename, source_code_hash]
  }
}

# Lambda Security Group
resource "aws_security_group" "lambda" {
  name_prefix = "lambda-"
  vpc_id      = var.vpc_id

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = var.tags
}

# EventBridge Rule for Expired Issues
resource "aws_cloudwatch_event_rule" "expired_issues" {
  name_prefix         = "expired-issues-"
  schedule_expression = "cron(0 5 * * FRI *)"  # Friday 5 AM PST

  tags = var.tags
}

resource "aws_cloudwatch_event_target" "expired_issues" {
  rule      = aws_cloudwatch_event_rule.expired_issues.name
  target_id = "expired-issues-lambda"
  arn       = aws_lambda_function.expired_issues_resolver.arn

  retry_policy {
    maximum_event_age       = 3600
    maximum_retry_attempts  = 2
  }

  dead_letter_config {
    arn = aws_sqs_queue.dlq.arn
  }
}

resource "aws_lambda_permission" "expired_issues_eventbridge" {
  statement_id  = "AllowExecutionFromEventBridge"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.expired_issues_resolver.function_name
  principal     = "events.amazonaws.com"
  source_arn    = aws_cloudwatch_event_rule.expired_issues.arn
}

# EventBridge Rule for Data Quality
resource "aws_cloudwatch_event_rule" "data_quality" {
  name_prefix         = "data-quality-"
  schedule_expression = "cron(0 7 * * ? *)"  # Daily 7 AM PST

  tags = var.tags
}

resource "aws_cloudwatch_event_target" "data_quality" {
  rule      = aws_cloudwatch_event_rule.data_quality.name
  target_id = "data-quality-lambda"
  arn       = aws_lambda_function.data_quality_alerter.arn

  retry_policy {
    maximum_event_age       = 3600
    maximum_retry_attempts  = 2
  }

  dead_letter_config {
    arn = aws_sqs_queue.dlq.arn
  }
}

resource "aws_lambda_permission" "data_quality_eventbridge" {
  statement_id  = "AllowExecutionFromEventBridge"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.data_quality_alerter.function_name
  principal     = "events.amazonaws.com"
  source_arn    = aws_cloudwatch_event_rule.data_quality.arn
}

# Dead Letter Queue for Lambda
resource "aws_sqs_queue" "dlq" {
  name_prefix = "lambda-dlq-"

  tags = var.tags
}
