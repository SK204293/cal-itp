variable "environment" {
  description = "Environment name"
  type        = string
}

variable "project_name" {
  description = "Project name"
  type        = string
}

variable "vpc_id" {
  description = "VPC ID"
  type        = string
}

variable "private_subnets" {
  description = "Private subnet IDs"
  type        = list(string)
}

variable "lambda_role_arn" {
  description = "Lambda execution role ARN"
  type        = string
}

variable "secrets_arn" {
  description = "Secrets Manager base ARN"
  type        = string
}

variable "airtable_base_id" {
  description = "Airtable base ID"
  type        = string
  default     = ""
}

variable "snowflake_account" {
  description = "Snowflake account"
  type        = string
  default     = ""
}

variable "slack_webhook_url" {
  description = "Slack webhook URL"
  type        = string
  default     = ""
  sensitive   = true
}

variable "tags" {
  description = "Tags"
  type        = map(string)
}
