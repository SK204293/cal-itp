"""Snowflake Storage Integration Module"""

resource "snowflake_storage_integration" "s3" {
  name            = "s3_integration"
  storage_allowed_locations = ["s3://calitp-data-raw/"]
  storage_provider = "S3"
  storage_aws_role_arn = var.snowflake_role_arn
  enabled         = true

  comment = "S3 storage integration for Snowpipe"
}

# External stage for S3
resource "snowflake_stage" "s3_raw" {
  name      = "s3_raw_stage"
  database  = "CALITP_RAW"
  schema    = "RAW"
  url       = "s3://calitp-data-raw/"
  file_format = "TYPE = PARQUET"

  storage_integration_name = snowflake_storage_integration.s3.name

  comment = "S3 external stage for raw data"
}
