variable "environment" {
  description = "Environment name"
  type        = string
}

variable "project_name" {
  description = "Project name"
  type        = string
}

variable "data_bucket_name" {
  description = "S3 bucket name for raw data"
  type        = string
}

variable "staged_bucket_name" {
  description = "S3 bucket name for staged data"
  type        = string
}

variable "mwaa_dags_bucket_name" {
  description = "S3 bucket name for MWAA DAGs"
  type        = string
}

variable "enable_logging" {
  description = "Enable access logging"
  type        = bool
}

variable "log_retention_days" {
  description = "CloudWatch log retention in days"
  type        = number
}

variable "snowflake_storage_role" {
  description = "Snowflake storage role ARN"
  type        = string
}

variable "tags" {
  description = "Tags to apply to resources"
  type        = map(string)
}
