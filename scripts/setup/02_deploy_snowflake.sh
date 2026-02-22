#!/bin/bash
set -euo pipefail

# Deploy Snowflake Objects
# Executes DDL scripts in order to set up database, schemas, and objects
# Usage: ./02_deploy_snowflake.sh <environment>

ENVIRONMENT="${1:-dev}"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"

log_info() { echo "[INFO] $1"; }
log_error() { echo "[ERROR] $1" >&2; }

log_info "=== Snowflake Deployment ==="
log_info "Environment: $ENVIRONMENT"

# Check for SnowSQL
if ! command -v snowsql &> /dev/null; then
    log_error "snowsql CLI not found. Please install Snowflake CLI."
    exit 1
fi

# Load environment configuration
if [ ! -f "$PROJECT_ROOT/config/snowflake_${ENVIRONMENT}.env" ]; then
    log_error "Config file not found: $PROJECT_ROOT/config/snowflake_${ENVIRONMENT}.env"
    exit 1
fi

set -a
source "$PROJECT_ROOT/config/snowflake_${ENVIRONMENT}.env"
set +a

log_info "Snowflake Account: $SNOWFLAKE_ACCOUNT"
log_info "Snowflake User: $SNOWFLAKE_USER"
log_info "Snowflake Database: $SNOWFLAKE_DATABASE"

# Create temporary directory for scripts
TEMP_DIR=$(mktemp -d)
trap "rm -rf $TEMP_DIR" EXIT

# Generate DDL scripts from template
log_info "Generating DDL scripts..."

# 1. Create warehouse
cat > "$TEMP_DIR/01_create_warehouse.sql" <<EOF
-- Create compute warehouse
CREATE WAREHOUSE IF NOT EXISTS COMPUTE_WH
  WAREHOUSE_SIZE = MEDIUM
  AUTO_SUSPEND = 60
  AUTO_RESUME = TRUE
  COMMENT = 'General purpose compute warehouse for Cal-ITP';

CREATE WAREHOUSE IF NOT EXISTS DBT_WH
  WAREHOUSE_SIZE = LARGE
  AUTO_SUSPEND = 30
  AUTO_RESUME = TRUE
  COMMENT = 'Warehouse for dbt transformations';

-- Grant privileges
GRANT USAGE ON WAREHOUSE COMPUTE_WH TO ROLE TRANSFORMER;
GRANT USAGE ON WAREHOUSE DBT_WH TO ROLE TRANSFORMER;
EOF

# 2. Create databases and schemas
cat > "$TEMP_DIR/02_create_databases.sql" <<EOF
-- Create raw data database
CREATE DATABASE IF NOT EXISTS RAW
  COMMENT = 'Raw data from external sources';

CREATE SCHEMA IF NOT EXISTS RAW.GTFS_SCHEDULE
  COMMENT = 'GTFS schedule data (static stops, routes, trips, etc.)';

CREATE SCHEMA IF NOT EXISTS RAW.GTFS_REALTIME
  COMMENT = 'GTFS real-time feed data (vehicle positions, trip updates)';

CREATE SCHEMA IF NOT EXISTS RAW.PAYMENTS
  COMMENT = 'Payment and ridership data from Littlepay';

CREATE SCHEMA IF NOT EXISTS RAW.AIRTABLE
  COMMENT = 'Reference data from Airtable';

-- Create analytics database
CREATE DATABASE IF NOT EXISTS ANALYTICS
  COMMENT = 'Analytics and reporting data';

CREATE SCHEMA IF NOT EXISTS ANALYTICS.STAGING
  COMMENT = 'Staging layer with cleaned and standardized data';

CREATE SCHEMA IF NOT EXISTS ANALYTICS.MART
  COMMENT = 'Fact and dimension tables for reporting';

CREATE SCHEMA IF NOT EXISTS ANALYTICS.TEMPORARY
  COMMENT = 'Temporary tables and intermediate calculations';
EOF

# 3. Create file formats
cat > "$TEMP_DIR/03_create_file_formats.sql" <<EOF
-- Parquet file format for S3 data
CREATE FILE FORMAT IF NOT EXISTS RAW.parquet_format
  TYPE = PARQUET
  COMPRESSION = SNAPPY
  COMMENT = 'Parquet format for S3 staged data';

-- CSV file format (optional)
CREATE FILE FORMAT IF NOT EXISTS RAW.csv_format
  TYPE = CSV
  FIELD_DELIMITER = ','
  SKIP_HEADER = 1
  NULL_IF = ('NULL', 'null', '')
  COMMENT = 'CSV format for staged data';

-- JSON format for Kinesis records
CREATE FILE FORMAT IF NOT EXISTS RAW.json_format
  TYPE = JSON
  COMPRESSION = GZIP
  COMMENT = 'JSON format for Kinesis stream records';
EOF

# 4. Create storage integration
cat > "$TEMP_DIR/04_create_storage_integration.sql" <<EOF
-- Storage integration for S3
CREATE STORAGE INTEGRATION IF NOT EXISTS s3_integration
  TYPE = EXTERNAL_STAGE
  STORAGE_PROVIDER = 'S3'
  ENABLED = TRUE
  STORAGE_AWS_ROLE_ARN = 'arn:aws:iam::${AWS_ACCOUNT_ID}:role/snowflake-s3-role'
  STORAGE_ALLOWED_LOCATIONS = ('s3://calitp-data-staged/')
  COMMENT = 'Integration for S3 data staging';

-- Describe to get external ID for AWS role configuration
DESC STORAGE INTEGRATION s3_integration;
EOF

# 5. Create stages
cat > "$TEMP_DIR/05_create_stages.sql" <<EOF
-- GTFS schedule stage
CREATE STAGE IF NOT EXISTS RAW.gtfs_schedule_stage
  URL = 's3://calitp-data-staged/gtfs_schedule/'
  STORAGE_INTEGRATION = s3_integration
  FILE_FORMAT = RAW.parquet_format
  COMMENT = 'Stage for GTFS schedule Parquet files';

-- GTFS real-time stage
CREATE STAGE IF NOT EXISTS RAW.gtfs_rt_stage
  URL = 's3://calitp-data-staged/gtfs_realtime/'
  STORAGE_INTEGRATION = s3_integration
  FILE_FORMAT = RAW.json_format
  COMMENT = 'Stage for GTFS real-time JSON files';

-- Payments stage
CREATE STAGE IF NOT EXISTS RAW.payments_stage
  URL = 's3://calitp-data-staged/payments/'
  STORAGE_INTEGRATION = s3_integration
  FILE_FORMAT = RAW.parquet_format
  COMMENT = 'Stage for Littlepay payment data';

-- Airtable stage
CREATE STAGE IF NOT EXISTS RAW.airtable_stage
  URL = 's3://calitp-data-staged/airtable/'
  STORAGE_INTEGRATION = s3_integration
  FILE_FORMAT = RAW.parquet_format
  COMMENT = 'Stage for Airtable reference data';
EOF

# 6. Create raw tables
cat > "$TEMP_DIR/06_create_raw_tables.sql" <<EOF
-- GTFS Schedule tables
CREATE TABLE IF NOT EXISTS RAW.GTFS_SCHEDULE.AGENCY (
  id STRING PRIMARY KEY,
  agency_id STRING,
  agency_name STRING,
  agency_url STRING,
  agency_timezone STRING,
  agency_lang STRING,
  agency_phone STRING,
  agency_fare_url STRING,
  _load_ts TIMESTAMP_NTZ,
  _file_name STRING
);

CREATE TABLE IF NOT EXISTS RAW.GTFS_SCHEDULE.STOPS (
  id STRING PRIMARY KEY,
  stop_id STRING,
  stop_code STRING,
  stop_name STRING,
  stop_desc STRING,
  stop_lat FLOAT,
  stop_lon FLOAT,
  zone_id STRING,
  stop_url STRING,
  location_type STRING,
  parent_station STRING,
  stop_timezone STRING,
  wheelchair_boarding STRING,
  _load_ts TIMESTAMP_NTZ,
  _file_name STRING
);

CREATE TABLE IF NOT EXISTS RAW.GTFS_SCHEDULE.ROUTES (
  id STRING PRIMARY KEY,
  route_id STRING,
  agency_id STRING,
  route_short_name STRING,
  route_long_name STRING,
  route_desc STRING,
  route_type STRING,
  route_url STRING,
  route_color STRING,
  route_text_color STRING,
  _load_ts TIMESTAMP_NTZ,
  _file_name STRING
);

CREATE TABLE IF NOT EXISTS RAW.GTFS_SCHEDULE.TRIPS (
  id STRING PRIMARY KEY,
  route_id STRING,
  service_id STRING,
  trip_id STRING,
  trip_headsign STRING,
  trip_short_name STRING,
  direction_id STRING,
  block_id STRING,
  shape_id STRING,
  wheelchair_accessible STRING,
  _load_ts TIMESTAMP_NTZ,
  _file_name STRING
);

CREATE TABLE IF NOT EXISTS RAW.GTFS_SCHEDULE.STOP_TIMES (
  id STRING PRIMARY KEY,
  trip_id STRING,
  arrival_time STRING,
  departure_time STRING,
  stop_id STRING,
  stop_sequence STRING,
  stop_headsign STRING,
  pickup_type STRING,
  drop_off_type STRING,
  continuous_pickup STRING,
  continuous_drop_off STRING,
  shape_dist_traveled FLOAT,
  _load_ts TIMESTAMP_NTZ,
  _file_name STRING
);

-- Payments tables
CREATE TABLE IF NOT EXISTS RAW.PAYMENTS.RIDES (
  ride_id STRING PRIMARY KEY,
  user_id STRING,
  card_id STRING,
  agency_id STRING,
  route_id STRING,
  boarding_stop_id STRING,
  alighting_stop_id STRING,
  boarding_time TIMESTAMP_NTZ,
  alighting_time TIMESTAMP_NTZ,
  fare_amount DECIMAL(10, 2),
  transaction_date DATE,
  _load_ts TIMESTAMP_NTZ
);

CREATE TABLE IF NOT EXISTS RAW.PAYMENTS.AUTHORIZATIONS (
  auth_id STRING PRIMARY KEY,
  user_id STRING,
  card_id STRING,
  amount DECIMAL(10, 2),
  auth_code STRING,
  auth_time TIMESTAMP_NTZ,
  status STRING,
  _load_ts TIMESTAMP_NTZ
);

CREATE TABLE IF NOT EXISTS RAW.PAYMENTS.SETTLEMENTS (
  settlement_id STRING PRIMARY KEY,
  settlement_date DATE,
  total_amount DECIMAL(12, 2),
  transaction_count INT,
  status STRING,
  settled_at TIMESTAMP_NTZ,
  _load_ts TIMESTAMP_NTZ
);
EOF

# Execute scripts in order
log_info "Executing Snowflake DDL scripts..."

for script in "$TEMP_DIR"/*.sql; do
    log_info "Executing: $(basename $script)"
    snowsql -a "$SNOWFLAKE_ACCOUNT" -u "$SNOWFLAKE_USER" -f "$script" || {
        log_error "Failed to execute $(basename $script)"
        exit 1
    }
done

log_info "=== Snowflake Deployment Complete ==="
echo ""
echo "Created:"
echo "  Warehouses: COMPUTE_WH, DBT_WH"
echo "  Databases: RAW, ANALYTICS"
echo "  Schemas: 5 total"
echo "  Tables: GTFS, Payments (9 total)"
echo ""
echo "Next steps:"
echo "  1. Update AWS role with external ID from DESC STORAGE INTEGRATION output"
echo "  2. Test S3 integration with: LIST @RAW.gtfs_schedule_stage"
echo "  3. Configure Snowpipes in terraform"
echo ""
