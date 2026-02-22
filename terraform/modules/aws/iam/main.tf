"""
IAM Module

Creates all IAM roles and policies for:
- MWAA Airflow environment
- ECS task execution
- Kinesis Firehose delivery
- Lambda functions
- Snowflake S3 access
"""

# MWAA Execution Role
resource "aws_iam_role" "mwaa_execution" {
  name_prefix           = "mwaa-exec-"
  assume_role_policy    = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Principal = {
          Service = "airflow.amazonaws.com"
          Service = "airflow-env.amazonaws.com"
        }
        Action = "sts:AssumeRole"
      }
    ]
  })

  tags = var.tags
}

# MWAA S3 Access Policy
resource "aws_iam_role_policy" "mwaa_s3" {
  name_prefix = "mwaa-s3-"
  role        = aws_iam_role.mwaa_execution.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "s3:ListBucket",
          "s3:GetObject",
          "s3:PutObject",
          "s3:DeleteObject"
        ]
        Resource = [
          "arn:aws:s3:::calitp-mwaa-dags*",
          "arn:aws:s3:::calitp-data-raw*"
        ]
      },
      {
        Effect = "Allow"
        Action = [
          "s3:ListAllMyBuckets",
          "s3:GetBucketVersioning"
        ]
        Resource = "*"
      }
    ]
  })
}

# MWAA ECS Policy
resource "aws_iam_role_policy" "mwaa_ecs" {
  name_prefix = "mwaa-ecs-"
  role        = aws_iam_role.mwaa_execution.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "ecs:RunTask",
          "ecs:DescribeTasks",
          "ecs:StopTask"
        ]
        Resource = [
          "arn:aws:ecs:*:${var.aws_account_id}:task/*",
          "arn:aws:ecs:*:${var.aws_account_id}:task-definition/*"
        ]
      },
      {
        Effect = "Allow"
        Action = [
          "ecs:DescribeCluster",
          "ecs:DescribeContainerInstances"
        ]
        Resource = "arn:aws:ecs:*:${var.aws_account_id}:cluster/*"
      },
      {
        Effect = "Allow"
        Action = [
          "iam:PassRole"
        ]
        Resource = [
          aws_iam_role.ecs_task.arn,
          aws_iam_role.ecs_task_execution.arn
        ]
      }
    ]
  })
}

# MWAA CloudWatch Logs Policy
resource "aws_iam_role_policy" "mwaa_logs" {
  name_prefix = "mwaa-logs-"
  role        = aws_iam_role.mwaa_execution.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "logs:CreateLogGroup",
          "logs:CreateLogStream",
          "logs:PutLogEvents",
          "logs:DescribeLogStreams"
        ]
        Resource = "arn:aws:logs:*:${var.aws_account_id}:*"
      }
    ]
  })
}

# MWAA Kinesis Policy
resource "aws_iam_role_policy" "mwaa_kinesis" {
  name_prefix = "mwaa-kinesis-"
  role        = aws_iam_role.mwaa_execution.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "kinesis:DescribeStream",
          "kinesis:ListStreams",
          "kinesis:GetRecords"
        ]
        Resource = "arn:aws:kinesis:*:${var.aws_account_id}:stream/*"
      }
    ]
  })
}

# MWAA SNS Policy
resource "aws_iam_role_policy" "mwaa_sns" {
  name_prefix = "mwaa-sns-"
  role        = aws_iam_role.mwaa_execution.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "sns:Publish"
        ]
        Resource = "arn:aws:sns:*:${var.aws_account_id}:*"
      }
    ]
  })
}

# MWAA Secrets Manager Policy
resource "aws_iam_role_policy" "mwaa_secrets" {
  name_prefix = "mwaa-secrets-"
  role        = aws_iam_role.mwaa_execution.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "secretsmanager:GetSecretValue"
        ]
        Resource = "arn:aws:secretsmanager:*:${var.aws_account_id}:secret:calitp/*"
      }
    ]
  })
}

# ECS Task Execution Role
resource "aws_iam_role" "ecs_task_execution" {
  name_prefix           = "ecs-task-exec-"
  assume_role_policy    = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Principal = {
          Service = "ecs-tasks.amazonaws.com"
        }
        Action = "sts:AssumeRole"
      }
    ]
  })

  tags = var.tags
}

# ECS Task Execution Policy
resource "aws_iam_role_policy_attachment" "ecs_task_execution_policy" {
  role       = aws_iam_role.ecs_task_execution.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonECSTaskExecutionRolePolicy"
}

# ECS Task Execution CloudWatch Logs
resource "aws_iam_role_policy" "ecs_task_execution_logs" {
  name_prefix = "ecs-exec-logs-"
  role        = aws_iam_role.ecs_task_execution.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "logs:CreateLogGroup",
          "logs:CreateLogStream",
          "logs:PutLogEvents"
        ]
        Resource = "arn:aws:logs:*:${var.aws_account_id}:*"
      },
      {
        Effect = "Allow"
        Action = [
          "ecr:GetAuthorizationToken"
        ]
        Resource = "*"
      }
    ]
  })
}

# ECS Task Role
resource "aws_iam_role" "ecs_task" {
  name_prefix           = "ecs-task-"
  assume_role_policy    = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Principal = {
          Service = "ecs-tasks.amazonaws.com"
        }
        Action = "sts:AssumeRole"
      }
    ]
  })

  tags = var.tags
}

# ECS Task S3 Policy
resource "aws_iam_role_policy" "ecs_task_s3" {
  name_prefix = "ecs-task-s3-"
  role        = aws_iam_role.ecs_task.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "s3:GetObject",
          "s3:PutObject",
          "s3:DeleteObject",
          "s3:ListBucket"
        ]
        Resource = [
          "arn:aws:s3:::calitp-data-raw*",
          "arn:aws:s3:::calitp-data-staged*"
        ]
      }
    ]
  })
}

# ECS Task Secrets Policy
resource "aws_iam_role_policy" "ecs_task_secrets" {
  name_prefix = "ecs-task-secrets-"
  role        = aws_iam_role.ecs_task.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "secretsmanager:GetSecretValue"
        ]
        Resource = "arn:aws:secretsmanager:*:${var.aws_account_id}:secret:calitp/*"
      }
    ]
  })
}

# ECS Task CloudWatch Logs
resource "aws_iam_role_policy" "ecs_task_logs" {
  name_prefix = "ecs-task-logs-"
  role        = aws_iam_role.ecs_task.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "logs:CreateLogStream",
          "logs:PutLogEvents"
        ]
        Resource = "arn:aws:logs:*:${var.aws_account_id}:*"
      }
    ]
  })
}

# Kinesis Firehose Role
resource "aws_iam_role" "kinesis_firehose" {
  name_prefix           = "kinesis-fh-"
  assume_role_policy    = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Principal = {
          Service = "firehose.amazonaws.com"
        }
        Action = "sts:AssumeRole"
      }
    ]
  })

  tags = var.tags
}

# Kinesis Firehose S3 Policy
resource "aws_iam_role_policy" "kinesis_firehose_s3" {
  name_prefix = "kinesis-fh-s3-"
  role        = aws_iam_role.kinesis_firehose.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "s3:AbortMultipartUpload",
          "s3:GetObject",
          "s3:ListBucket",
          "s3:ListBucketVersions",
          "s3:PutObject",
          "s3:PutObjectAcl"
        ]
        Resource = [
          "arn:aws:s3:::calitp-data-raw",
          "arn:aws:s3:::calitp-data-raw/*"
        ]
      }
    ]
  })
}

# Lambda Execution Role
resource "aws_iam_role" "lambda_execution" {
  name_prefix           = "lambda-exec-"
  assume_role_policy    = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Principal = {
          Service = "lambda.amazonaws.com"
        }
        Action = "sts:AssumeRole"
      }
    ]
  })

  tags = var.tags
}

# Lambda VPC Execution Role
resource "aws_iam_role_policy_attachment" "lambda_vpc_policy" {
  role       = aws_iam_role.lambda_execution.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSLambdaVPCAccessExecutionRole"
}

# Lambda Secrets Policy
resource "aws_iam_role_policy" "lambda_secrets" {
  name_prefix = "lambda-secrets-"
  role        = aws_iam_role.lambda_execution.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "secretsmanager:GetSecretValue"
        ]
        Resource = "arn:aws:secretsmanager:*:${var.aws_account_id}:secret:calitp/*"
      }
    ]
  })
}

# Snowflake S3 Role (for external stages)
resource "aws_iam_role" "snowflake_s3" {
  name_prefix           = "snowflake-s3-"
  assume_role_policy    = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Principal = {
          AWS = "arn:aws:iam::${var.aws_account_id}:root"
        }
        Action = "sts:AssumeRole"
        Condition = {
          StringEquals = {
            "sts:ExternalId" = "calitp-snowflake-integration"
          }
        }
      }
    ]
  })

  tags = var.tags
}

# Snowflake S3 Policy
resource "aws_iam_role_policy" "snowflake_s3" {
  name_prefix = "snowflake-s3-"
  role        = aws_iam_role.snowflake_s3.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "s3:GetObject",
          "s3:ListBucket",
          "s3:GetBucketVersioning",
          "s3:ListBucketVersions"
        ]
        Resource = [
          "arn:aws:s3:::calitp-data-raw",
          "arn:aws:s3:::calitp-data-raw/*"
        ]
      }
    ]
  })
}
