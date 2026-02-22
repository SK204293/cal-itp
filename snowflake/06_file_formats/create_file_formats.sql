/*==============================================================================
  Cal-ITP Snowflake File Format Setup

  Purpose: Define file format specifications for data ingestion
  Formats:
    - PARQUET_FORMAT: Apache Parquet format with Snappy compression
    - JSON_FORMAT: JSON format with outer array stripping
    - CSV_FORMAT: CSV format with standard delimiters

  Prerequisites: Execute after 05_storage_integration/create_storage_integration.sql

  Author: Cal-ITP Data Infrastructure Team
  Created: 2026-02-21
  Last Modified: 2026-02-21
==============================================================================*/

USE ROLE SYSADMIN;
USE DATABASE CALITP_PROD;
USE SCHEMA RAW;

-- ============================================================================
-- PARQUET File Format
-- ============================================================================
CREATE FILE FORMAT IF NOT EXISTS PARQUET_FORMAT
    TYPE = PARQUET
    COMPRESSION = SNAPPY
    BINARY_AS_TEXT = FALSE
    TRIM_SPACE = FALSE
    NULL_IF = ()
    COMMENT = 'Apache Parquet format with Snappy compression
              Used for GTFS schedule and realtime data ingestion.
              Provides efficient columnar storage and compression.
              Recommended for high-volume streaming data.';

-- ============================================================================
-- JSON File Format
-- ============================================================================
CREATE FILE FORMAT IF NOT EXISTS JSON_FORMAT
    TYPE = JSON
    STRIP_OUTER_ARRAY = TRUE
    ENABLE_OCTAL = FALSE
    ALLOW_DUPLICATE = FALSE
    COMMENT = 'JSON format with outer array stripping
              Used for Airtable API responses and metadata.
              STRIP_OUTER_ARRAY handles API responses that wrap
              results in an array at the top level.';

-- ============================================================================
-- CSV File Format
-- ============================================================================
CREATE FILE FORMAT IF NOT EXISTS CSV_FORMAT
    TYPE = CSV
    FIELD_DELIMITER = ','
    RECORD_DELIMITER = '\n'
    SKIP_HEADER = 1
    FIELD_OPTIONALLY_ENCLOSED_BY = '"'
    ESCAPE_UNENCLOSED_FIELD = NONE
    TRIM_SPACE = FALSE
    ERROR_ON_COLUMN_COUNT_MISMATCH = TRUE
    EMPTY_FIELD_AS_NULL = TRUE
    COMMENT = 'Standard CSV format with comma delimiter
              Used for supplementary data exports and reference files.
              Skips header row, handles quoted fields.';

-- ============================================================================
-- Grant File Format Access
-- ============================================================================
GRANT USAGE ON FILE FORMAT PARQUET_FORMAT TO ROLE DATA_ENGINEER;
GRANT USAGE ON FILE FORMAT PARQUET_FORMAT TO ROLE DBT_PROD_ROLE;
GRANT USAGE ON FILE FORMAT PARQUET_FORMAT TO ROLE AIRFLOW_ROLE;

GRANT USAGE ON FILE FORMAT JSON_FORMAT TO ROLE DATA_ENGINEER;
GRANT USAGE ON FILE FORMAT JSON_FORMAT TO ROLE DBT_PROD_ROLE;
GRANT USAGE ON FILE FORMAT JSON_FORMAT TO ROLE AIRFLOW_ROLE;

GRANT USAGE ON FILE FORMAT CSV_FORMAT TO ROLE DATA_ENGINEER;
GRANT USAGE ON FILE FORMAT CSV_FORMAT TO ROLE DBT_PROD_ROLE;
GRANT USAGE ON FILE FORMAT CSV_FORMAT TO ROLE AIRFLOW_ROLE;

-- ============================================================================
-- Summary
-- ============================================================================
-- Created 3 file formats in CALITP_PROD.RAW:
--
-- 1. PARQUET_FORMAT
--    Type: Apache Parquet
--    Compression: Snappy
--    Use: GTFS schedule and realtime data
--
-- 2. JSON_FORMAT
--    Type: JSON
--    Strip Outer Array: TRUE
--    Use: Airtable API responses and metadata
--
-- 3. CSV_FORMAT
--    Type: CSV
--    Delimiter: Comma
--    Header: Skip first row
--    Use: Reference files and supplementary data
--
-- Granted to: DATA_ENGINEER, DBT_PROD_ROLE, AIRFLOW_ROLE
--
-- Next steps: Run 07_stages/create_stages.sql
