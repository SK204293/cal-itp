# Production Terraform Variables

environment     = "prod"
project_name    = "calitp-snowflake"
aws_region      = "us-west-2"

# AWS Account ID - set via environment variable TF_VAR_aws_account_id
# aws_account_id = ""

vpc_cidr            = "10.0.0.0/16"
availability_zones  = ["us-west-2a", "us-west-2b", "us-west-2c"]

# Snowflake Configuration - set via environment variables:
# TF_VAR_snowflake_account
# TF_VAR_snowflake_user
# TF_VAR_snowflake_password
snowflake_region    = "us-west-2"
snowflake_warehouse = "compute"

# Database Configuration
snowflake_databases = {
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

# Warehouse Configuration
snowflake_warehouses = {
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

# MWAA Configuration
mwaa_environment_name = "calitp-prod"
mwaa_airflow_version  = "2.8.1"
mwaa_max_workers      = 10
mwaa_instance_type    = "mw1.medium"

# Kinesis Streams
kinesis_streams = {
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

# S3 Buckets
data_bucket_name       = "calitp-data-raw"
staged_bucket_name     = "calitp-data-staged"
mwaa_dags_bucket_name  = "calitp-mwaa-dags"

# Logging
enable_logging      = true
log_retention_days  = 30

# Tags
tags = {
  Owner       = "Data Platform Team"
  CostCenter  = "Data"
  Compliance  = "SOC2"
  Environment = "Production"
}
