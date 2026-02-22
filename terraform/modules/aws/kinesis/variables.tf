variable "environment" {
  description = "Environment name"
  type        = string
}

variable "project_name" {
  description = "Project name"
  type        = string
}

variable "kinesis_streams" {
  description = "Kinesis streams configuration"
  type = map(object({
    shard_count = number
    retention   = number
    description = string
  }))
}

variable "firehose_role_arn" {
  description = "Firehose execution role ARN"
  type        = string
}

variable "s3_bucket_name" {
  description = "S3 bucket ARN for Firehose delivery"
  type        = string
}

variable "tags" {
  description = "Tags to apply"
  type        = map(string)
}
