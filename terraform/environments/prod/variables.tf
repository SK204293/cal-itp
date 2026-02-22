variable "environment" {
  description = "Environment name (prod, staging, dev)"
  type        = string
  default     = "prod"
}

variable "project_name" {
  description = "Project name for tagging"
  type        = string
  default     = "calitp-snowflake"
}

variable "aws_region" {
  description = "AWS region"
  type        = string
  default     = "us-west-2"
}

variable "aws_account_id" {
  description = "AWS account ID"
  type        = string
  sensitive   = true
}

variable "vpc_cidr" {
  description = "CIDR block for VPC"
  type        = string
  default     = "10.0.0.0/16"
}

variable "availability_zones" {
  description = "Availability zones for multi-AZ deployment"
  type        = list(string)
  default     = ["us-west-2a", "us-west-2b", "us-west-2c"]
}

variable "snowflake_account" {
  description = "Snowflake account identifier"
  type        = string
  sensitive   = true
}

variable "snowflake_user" {
  description = "Snowflake admin username"
  type        = string
  sensitive   = true
}

variable "snowflake_password" {
  description = "Snowflake admin password"
  type        = string
  sensitive   = true
}

variable "snowflake_region" {
  description = "Snowflake region (e.g., us-west-2)"
  type        = string
  default     = "us-west-2"
}

variable "snowflake_warehouse" {
  description = "Default Snowflake warehouse"
  type        = string
  default     = "compute"
}

variable "snowflake_databases" {
  description = "Snowflake databases to create"
  type = map(object({
    description = string
  }))
  default = {
    calitp_raw = {
      description = "Raw data ingestion layer"
    }
    calitp_analytics = {
      description = "Analytics-ready transformed data"
    }
    calitp_reporting = {
      description = "Reporting and BI layer"
    }
  }
}

variable "snowflake_warehouses" {
  description = "Snowflake warehouse configurations"
  type = map(object({
    size              = string
    auto_suspend      = number
    auto_resume       = bool
    initially_suspended = bool
  }))
  default = {
    compute = {
      size                = "SMALL"
      auto_suspend        = 10
      auto_resume         = true
      initially_suspended = false
    }
    analytics = {
      size                = "MEDIUM"
      auto_suspend        = 15
      auto_resume         = true
      initially_suspended = false
    }
    reporting = {
      size                = "LARGE"
      auto_suspend        = 30
      auto_resume         = true
      initially_suspended = false
    }
    realtime = {
      size                = "XSMALL"
      auto_suspend        = 5
      auto_resume         = true
      initially_suspended = false
    }
    maintenance = {
      size                = "SMALL"
      auto_suspend        = 60
      auto_resume         = false
      initially_suspended = true
    }
  }
}

variable "snowflake_roles" {
  description = "Snowflake RBAC roles"
  type = map(object({
    description = string
  }))
  default = {
    transformer = {
      description = "dbt transformation role"
    }
    analyst = {
      description = "Data analyst role"
    }
    bi_tool = {
      description = "BI tool service account"
    }
    data_engineer = {
      description = "Data engineer role"
    }
    analyst_readonly = {
      description = "Read-only analyst role"
    }
    admin = {
      description = "Administrative role"
    }
    loader = {
      description = "Data loading service role"
    }
    viewer = {
      description = "Read-only viewer role"
    }
  }
}

variable "mwaa_environment_name" {
  description = "MWAA environment name"
  type        = string
  default     = "calitp-prod"
}

variable "mwaa_airflow_version" {
  description = "Apache Airflow version"
  type        = string
  default     = "2.8.1"
}

variable "mwaa_max_workers" {
  description = "Max number of MWAA workers"
  type        = number
  default     = 10
}

variable "mwaa_instance_type" {
  description = "MWAA Celery instance type"
  type        = string
  default     = "mw1.medium"
}

variable "kinesis_streams" {
  description = "Kinesis streams configuration"
  type = map(object({
    shard_count = number
    retention   = number
    description = string
  }))
  default = {
    "calitp-gtfs-rt-vehicle-positions" = {
      shard_count = 4
      retention   = 24
      description = "GTFS Realtime vehicle positions"
    }
    "calitp-gtfs-rt-trip-updates" = {
      shard_count = 2
      retention   = 24
      description = "GTFS Realtime trip updates"
    }
  }
}

variable "ecs_task_definitions" {
  description = "ECS task definitions to create"
  type = list(object({
    name       = string
    cpu        = number
    memory     = number
    image      = string
    description = string
  }))
  default = [
    {
      name        = "gtfs-downloader"
      cpu         = 512
      memory      = 1024
      image       = "calitp-gtfs-downloader"
      description = "GTFS schedule download task"
    },
    {
      name        = "airtable-extractor"
      cpu         = 256
      memory      = 512
      image       = "calitp-airtable-extractor"
      description = "Airtable extraction task"
    },
    {
      name        = "dbt-runner"
      cpu         = 512
      memory      = 2048
      image       = "calitp-dbt-runner"
      description = "dbt transformation task"
    },
    {
      name        = "gtfs-rt-producer"
      cpu         = 256
      memory      = 512
      image       = "calitp-gtfs-rt-producer"
      description = "GTFS realtime producer"
    },
    {
      name        = "payments-etl"
      cpu         = 256
      memory      = 512
      image       = "calitp-payments-etl"
      description = "Littlepay ETL task"
    }
  ]
}

variable "data_bucket_name" {
  description = "S3 bucket for raw data"
  type        = string
  default     = "calitp-data-raw"
}

variable "staged_bucket_name" {
  description = "S3 bucket for staged data"
  type        = string
  default     = "calitp-data-staged"
}

variable "mwaa_dags_bucket_name" {
  description = "S3 bucket for MWAA DAGs"
  type        = string
  default     = "calitp-mwaa-dags"
}

variable "enable_logging" {
  description = "Enable CloudWatch logging"
  type        = bool
  default     = true
}

variable "log_retention_days" {
  description = "CloudWatch log retention in days"
  type        = number
  default     = 30
}

variable "tags" {
  description = "Additional tags to apply"
  type        = map(string)
  default = {
    Owner       = "Data Platform Team"
    CostCenter  = "Data"
    Compliance  = "SOC2"
  }
}
