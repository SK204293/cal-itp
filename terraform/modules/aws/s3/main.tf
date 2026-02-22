"""
S3 Module

Creates S3 buckets for data storage with:
- Lifecycle policies
- Encryption
- Versioning
- VPC endpoint access
- Event notifications
"""

# Raw Data Bucket
resource "aws_s3_bucket" "data_raw" {
  bucket = var.data_bucket_name

  tags = merge(
    var.tags,
    {
      Name = var.data_bucket_name
    }
  )
}

resource "aws_s3_bucket_versioning" "data_raw" {
  bucket = aws_s3_bucket.data_raw.id

  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "data_raw" {
  bucket = aws_s3_bucket.data_raw.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_bucket_lifecycle_configuration" "data_raw" {
  bucket = aws_s3_bucket.data_raw.id

  rule {
    id     = "archive-old-versions"
    status = "Enabled"

    noncurrent_version_transition {
      noncurrent_days = 90
      storage_class   = "GLACIER"
    }

    noncurrent_version_expiration {
      noncurrent_days = 365
    }
  }

  rule {
    id     = "delete-incomplete-multipart"
    status = "Enabled"

    abort_incomplete_multipart_upload {
      days_after_initiation = 7
    }
  }
}

resource "aws_s3_bucket_public_access_block" "data_raw" {
  bucket = aws_s3_bucket.data_raw.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Staged Data Bucket
resource "aws_s3_bucket" "data_staged" {
  bucket = var.staged_bucket_name

  tags = merge(
    var.tags,
    {
      Name = var.staged_bucket_name
    }
  )
}

resource "aws_s3_bucket_versioning" "data_staged" {
  bucket = aws_s3_bucket.data_staged.id

  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "data_staged" {
  bucket = aws_s3_bucket.data_staged.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_bucket_lifecycle_configuration" "data_staged" {
  bucket = aws_s3_bucket.data_staged.id

  rule {
    id     = "delete-old-staged"
    status = "Enabled"

    expiration {
      days = 30
    }
  }
}

resource "aws_s3_bucket_public_access_block" "data_staged" {
  bucket = aws_s3_bucket.data_staged.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# MWAA DAGs Bucket
resource "aws_s3_bucket" "mwaa_dags" {
  bucket = var.mwaa_dags_bucket_name

  tags = merge(
    var.tags,
    {
      Name = var.mwaa_dags_bucket_name
    }
  )
}

resource "aws_s3_bucket_versioning" "mwaa_dags" {
  bucket = aws_s3_bucket.mwaa_dags.id

  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "mwaa_dags" {
  bucket = aws_s3_bucket.mwaa_dags.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_bucket_public_access_block" "mwaa_dags" {
  bucket = aws_s3_bucket.mwaa_dags.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# S3 Event Notifications for Snowpipe
resource "aws_sqs_queue" "snowpipe_notifications" {
  name_prefix = "snowpipe-"

  visibility_timeout_seconds = 300
  message_retention_seconds  = 1209600

  tags = var.tags
}

resource "aws_s3_bucket_notification" "data_raw_to_sqs" {
  bucket = aws_s3_bucket.data_raw.id

  queue {
    queue_arn = aws_sqs_queue.snowpipe_notifications.arn
    events    = ["s3:ObjectCreated:*"]
    filter_prefix = ""
  }
}

# SQS Queue Policy for S3
resource "aws_sqs_queue_policy" "snowpipe_notifications" {
  queue_url = aws_sqs_queue.snowpipe_notifications.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Principal = {
          Service = "s3.amazonaws.com"
        }
        Action = "sqs:SendMessage"
        Resource = aws_sqs_queue.snowpipe_notifications.arn
        Condition = {
          ArnEquals = {
            "aws:SourceArn" = aws_s3_bucket.data_raw.arn
          }
        }
      }
    ]
  })
}
