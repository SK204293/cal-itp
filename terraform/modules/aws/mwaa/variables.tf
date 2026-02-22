variable "environment_name" {
  description = "MWAA environment name"
  type        = string
}

variable "airflow_version" {
  description = "Apache Airflow version"
  type        = string
  default     = "2.8.1"
}

variable "instance_type" {
  description = "Celery instance type (mw1.small, mw1.medium, mw1.large)"
  type        = string
}

variable "max_workers" {
  description = "Maximum number of workers"
  type        = number
}

variable "vpc_id" {
  description = "VPC ID"
  type        = string
}

variable "private_subnets" {
  description = "Private subnet IDs"
  type        = list(string)
}

variable "security_group_ids" {
  description = "Security group IDs"
  type        = list(string)
}

variable "dags_bucket_name" {
  description = "S3 bucket name for DAGs"
  type        = string
}

variable "dags_s3_path" {
  description = "S3 path for DAGs"
  type        = string
}

variable "requirements_s3_path" {
  description = "S3 path for requirements.txt"
  type        = string
}

variable "plugins_s3_path" {
  description = "S3 path for plugins"
  type        = string
}

variable "execution_role_arn" {
  description = "IAM role ARN for MWAA execution"
  type        = string
}

variable "enable_logging" {
  description = "Enable CloudWatch logging"
  type        = bool
}

variable "dag_log_retention" {
  description = "DAG log retention in days"
  type        = number
  default     = 7
}

variable "scheduler_log_retention" {
  description = "Scheduler log retention in days"
  type        = number
  default     = 7
}

variable "webserver_log_retention" {
  description = "Webserver log retention in days"
  type        = number
  default     = 7
}

variable "tags" {
  description = "Tags to apply to resources"
  type        = map(string)
}
