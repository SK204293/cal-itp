/*==============================================================================
  Cal-ITP Snowflake Snowpipe Setup

  Purpose: Define Snowpipe continuous data ingestion pipelines
  Pipes: GTFS Schedule, GTFS Realtime, Airtable, and Payment data

  Features:
    - AUTO_INGEST = TRUE: Continuous ingestion triggered by S3 events
    - MATCH_BY_COLUMN_NAME: Maps S3 columns to table schema
    - Error handling and optional columns support

  Prerequisites:
    - External stages created (07_stages/create_stages.sql)
    - Raw tables created with appropriate schema

  Author: Cal-ITP Data Infrastructure Team
  Created: 2026-02-21
  Last Modified: 2026-02-21
==============================================================================*/

USE ROLE SYSADMIN;
USE DATABASE CALITP_PROD;
USE SCHEMA RAW;

-- ============================================================================
-- GTFS Schedule Pipes
-- ============================================================================

-- Routes data pipe
CREATE PIPE IF NOT EXISTS GTFS_SCHEDULE_ROUTES_PIPE
    AUTO_INGEST = TRUE
    INTEGRATION = 'S3_CALITP_INTEGRATION'
    AS
    COPY INTO GTFS_SCHEDULE_ROUTES
    FROM @GTFS_SCHEDULE_STAGE/routes/
    FILE_FORMAT = (TYPE = PARQUET)
    MATCH_BY_COLUMN_NAME = CASE_INSENSITIVE
    ON_ERROR = CONTINUE;

-- Stops data pipe
CREATE PIPE IF NOT EXISTS GTFS_SCHEDULE_STOPS_PIPE
    AUTO_INGEST = TRUE
    INTEGRATION = 'S3_CALITP_INTEGRATION'
    AS
    COPY INTO GTFS_SCHEDULE_STOPS
    FROM @GTFS_SCHEDULE_STAGE/stops/
    FILE_FORMAT = (TYPE = PARQUET)
    MATCH_BY_COLUMN_NAME = CASE_INSENSITIVE
    ON_ERROR = CONTINUE;

-- Trips data pipe
CREATE PIPE IF NOT EXISTS GTFS_SCHEDULE_TRIPS_PIPE
    AUTO_INGEST = TRUE
    INTEGRATION = 'S3_CALITP_INTEGRATION'
    AS
    COPY INTO GTFS_SCHEDULE_TRIPS
    FROM @GTFS_SCHEDULE_STAGE/trips/
    FILE_FORMAT = (TYPE = PARQUET)
    MATCH_BY_COLUMN_NAME = CASE_INSENSITIVE
    ON_ERROR = CONTINUE;

-- Stop times data pipe
CREATE PIPE IF NOT EXISTS GTFS_SCHEDULE_STOP_TIMES_PIPE
    AUTO_INGEST = TRUE
    INTEGRATION = 'S3_CALITP_INTEGRATION'
    AS
    COPY INTO GTFS_SCHEDULE_STOP_TIMES
    FROM @GTFS_SCHEDULE_STAGE/stop_times/
    FILE_FORMAT = (TYPE = PARQUET)
    MATCH_BY_COLUMN_NAME = CASE_INSENSITIVE
    ON_ERROR = CONTINUE;

-- Calendar data pipe
CREATE PIPE IF NOT EXISTS GTFS_SCHEDULE_CALENDAR_PIPE
    AUTO_INGEST = TRUE
    INTEGRATION = 'S3_CALITP_INTEGRATION'
    AS
    COPY INTO GTFS_SCHEDULE_CALENDAR
    FROM @GTFS_SCHEDULE_STAGE/calendar/
    FILE_FORMAT = (TYPE = PARQUET)
    MATCH_BY_COLUMN_NAME = CASE_INSENSITIVE
    ON_ERROR = CONTINUE;

-- Shapes data pipe
CREATE PIPE IF NOT EXISTS GTFS_SCHEDULE_SHAPES_PIPE
    AUTO_INGEST = TRUE
    INTEGRATION = 'S3_CALITP_INTEGRATION'
    AS
    COPY INTO GTFS_SCHEDULE_SHAPES
    FROM @GTFS_SCHEDULE_STAGE/shapes/
    FILE_FORMAT = (TYPE = PARQUET)
    MATCH_BY_COLUMN_NAME = CASE_INSENSITIVE
    ON_ERROR = CONTINUE;

-- Agency data pipe
CREATE PIPE IF NOT EXISTS GTFS_SCHEDULE_AGENCY_PIPE
    AUTO_INGEST = TRUE
    INTEGRATION = 'S3_CALITP_INTEGRATION'
    AS
    COPY INTO GTFS_SCHEDULE_AGENCY
    FROM @GTFS_SCHEDULE_STAGE/agency/
    FILE_FORMAT = (TYPE = PARQUET)
    MATCH_BY_COLUMN_NAME = CASE_INSENSITIVE
    ON_ERROR = CONTINUE;

-- ============================================================================
-- GTFS Realtime Pipes
-- ============================================================================

-- Vehicle positions realtime pipe
CREATE PIPE IF NOT EXISTS GTFS_RT_VEHICLE_POSITIONS_PIPE
    AUTO_INGEST = TRUE
    INTEGRATION = 'S3_CALITP_INTEGRATION'
    AS
    COPY INTO GTFS_RT_VEHICLE_POSITIONS
    FROM @GTFS_RT_VEHICLE_POSITIONS_STAGE
    FILE_FORMAT = (TYPE = PARQUET)
    MATCH_BY_COLUMN_NAME = CASE_INSENSITIVE
    ON_ERROR = CONTINUE;

-- Trip updates realtime pipe
CREATE PIPE IF NOT EXISTS GTFS_RT_TRIP_UPDATES_PIPE
    AUTO_INGEST = TRUE
    INTEGRATION = 'S3_CALITP_INTEGRATION'
    AS
    COPY INTO GTFS_RT_TRIP_UPDATES
    FROM @GTFS_RT_TRIP_UPDATES_STAGE
    FILE_FORMAT = (TYPE = PARQUET)
    MATCH_BY_COLUMN_NAME = CASE_INSENSITIVE
    ON_ERROR = CONTINUE;

-- Service alerts realtime pipe
CREATE PIPE IF NOT EXISTS GTFS_RT_SERVICE_ALERTS_PIPE
    AUTO_INGEST = TRUE
    INTEGRATION = 'S3_CALITP_INTEGRATION'
    AS
    COPY INTO GTFS_RT_SERVICE_ALERTS
    FROM @GTFS_RT_SERVICE_ALERTS_STAGE
    FILE_FORMAT = (TYPE = PARQUET)
    MATCH_BY_COLUMN_NAME = CASE_INSENSITIVE
    ON_ERROR = CONTINUE;

-- ============================================================================
-- Airtable Metadata Pipes
-- ============================================================================

-- Organizations master data pipe
CREATE PIPE IF NOT EXISTS AIRTABLE_ORGANIZATIONS_PIPE
    AUTO_INGEST = TRUE
    INTEGRATION = 'S3_CALITP_INTEGRATION'
    AS
    COPY INTO AIRTABLE_ORGANIZATIONS
    FROM @AIRTABLE_STAGE/organizations/
    FILE_FORMAT = (TYPE = JSON)
    MATCH_BY_COLUMN_NAME = CASE_INSENSITIVE
    ON_ERROR = CONTINUE;

-- GTFS datasets registry pipe
CREATE PIPE IF NOT EXISTS AIRTABLE_GTFS_DATASETS_PIPE
    AUTO_INGEST = TRUE
    INTEGRATION = 'S3_CALITP_INTEGRATION'
    AS
    COPY INTO AIRTABLE_GTFS_DATASETS
    FROM @AIRTABLE_STAGE/gtfs_datasets/
    FILE_FORMAT = (TYPE = JSON)
    MATCH_BY_COLUMN_NAME = CASE_INSENSITIVE
    ON_ERROR = CONTINUE;

-- Services definitions pipe
CREATE PIPE IF NOT EXISTS AIRTABLE_SERVICES_PIPE
    AUTO_INGEST = TRUE
    INTEGRATION = 'S3_CALITP_INTEGRATION'
    AS
    COPY INTO AIRTABLE_SERVICES
    FROM @AIRTABLE_STAGE/services/
    FILE_FORMAT = (TYPE = JSON)
    MATCH_BY_COLUMN_NAME = CASE_INSENSITIVE
    ON_ERROR = CONTINUE;

-- Quality issues tracking pipe
CREATE PIPE IF NOT EXISTS AIRTABLE_QUALITY_ISSUES_PIPE
    AUTO_INGEST = TRUE
    INTEGRATION = 'S3_CALITP_INTEGRATION'
    AS
    COPY INTO AIRTABLE_QUALITY_ISSUES
    FROM @AIRTABLE_STAGE/quality_issues/
    FILE_FORMAT = (TYPE = JSON)
    MATCH_BY_COLUMN_NAME = CASE_INSENSITIVE
    ON_ERROR = CONTINUE;

-- ============================================================================
-- Payment Data Pipes
-- ============================================================================

-- Rides transaction pipe
CREATE PIPE IF NOT EXISTS PAYMENTS_RIDES_PIPE
    AUTO_INGEST = TRUE
    INTEGRATION = 'S3_CALITP_INTEGRATION'
    AS
    COPY INTO PAYMENTS_RIDES
    FROM @PAYMENTS_STAGE/rides/
    FILE_FORMAT = (TYPE = PARQUET)
    MATCH_BY_COLUMN_NAME = CASE_INSENSITIVE
    ON_ERROR = CONTINUE;

-- Payment authorizations pipe
CREATE PIPE IF NOT EXISTS PAYMENTS_AUTHORIZATIONS_PIPE
    AUTO_INGEST = TRUE
    INTEGRATION = 'S3_CALITP_INTEGRATION'
    AS
    COPY INTO PAYMENTS_AUTHORIZATIONS
    FROM @PAYMENTS_STAGE/authorizations/
    FILE_FORMAT = (TYPE = PARQUET)
    MATCH_BY_COLUMN_NAME = CASE_INSENSITIVE
    ON_ERROR = CONTINUE;

-- Settlement data pipe
CREATE PIPE IF NOT EXISTS PAYMENTS_SETTLEMENTS_PIPE
    AUTO_INGEST = TRUE
    INTEGRATION = 'S3_CALITP_INTEGRATION'
    AS
    COPY INTO PAYMENTS_SETTLEMENTS
    FROM @PAYMENTS_STAGE/settlements/
    FILE_FORMAT = (TYPE = PARQUET)
    MATCH_BY_COLUMN_NAME = CASE_INSENSITIVE
    ON_ERROR = CONTINUE;

-- ============================================================================
-- Summary
-- ============================================================================
-- Created 18 Snowpipes for continuous data ingestion:
--
-- GTFS Schedule Pipes (7):
--   - GTFS_SCHEDULE_ROUTES_PIPE
--   - GTFS_SCHEDULE_STOPS_PIPE
--   - GTFS_SCHEDULE_TRIPS_PIPE
--   - GTFS_SCHEDULE_STOP_TIMES_PIPE
--   - GTFS_SCHEDULE_CALENDAR_PIPE
--   - GTFS_SCHEDULE_SHAPES_PIPE
--   - GTFS_SCHEDULE_AGENCY_PIPE
--
-- GTFS Realtime Pipes (3):
--   - GTFS_RT_VEHICLE_POSITIONS_PIPE
--   - GTFS_RT_TRIP_UPDATES_PIPE
--   - GTFS_RT_SERVICE_ALERTS_PIPE
--
-- Airtable Metadata Pipes (4):
--   - AIRTABLE_ORGANIZATIONS_PIPE
--   - AIRTABLE_GTFS_DATASETS_PIPE
--   - AIRTABLE_SERVICES_PIPE
--   - AIRTABLE_QUALITY_ISSUES_PIPE
--
-- Payment Data Pipes (3):
--   - PAYMENTS_RIDES_PIPE
--   - PAYMENTS_AUTHORIZATIONS_PIPE
--   - PAYMENTS_SETTLEMENTS_PIPE
--
-- All pipes configured with:
--   - AUTO_INGEST = TRUE: Triggered by S3 events
--   - MATCH_BY_COLUMN_NAME: Schema evolution support
--   - ON_ERROR = CONTINUE: Graceful error handling
--
-- Prerequisites for Snowpipe to work:
--   1. Raw tables must be created (use corresponding DDL scripts)
--   2. S3 bucket must have event notifications enabled
--   3. IAM role must allow SNS subscription
--   4. Monitor pipe status: SHOW PIPES;
--   5. Manual load: ALTER PIPE pipe_name REFRESH;
--
-- Next steps: Run 09_streams/create_streams.sql
