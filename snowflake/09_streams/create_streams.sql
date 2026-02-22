/*==============================================================================
  Cal-ITP Snowflake Change Data Capture (CDC) Streams Setup

  Purpose: Create streams for Change Data Capture on raw data tables
  Streams enable detecting INSERT/UPDATE/DELETE operations on tables
  for downstream processing in tasks and stored procedures.

  Stream Features:
    - APPEND_ONLY = FALSE: Captures all DML operations
    - SHOW_INITIAL_ROWS = FALSE: Exclude existing rows
    - Tracks inserts, updates, deletes with metadata columns

  Streams Created:
    - GTFS_SCHEDULE_ROUTES_STREAM
    - GTFS_RT_VEHICLE_POSITIONS_STREAM
    - GTFS_RT_TRIP_UPDATES_STREAM
    - PAYMENTS_RIDES_STREAM
    - PAYMENTS_AUTHORIZATIONS_STREAM
    - AIRTABLE_GTFS_DATASETS_STREAM
    - AIRTABLE_ORGANIZATIONS_STREAM

  Prerequisites:
    - Raw tables must be created
    - Execute after 08_pipes/create_pipes.sql

  Author: Cal-ITP Data Infrastructure Team
  Created: 2026-02-21
  Last Modified: 2026-02-21

  References:
    - Snowflake Streams: https://docs.snowflake.com/en/user-guide/streams.html
    - Change Tracking: https://docs.snowflake.com/en/user-guide/streams-use.html
==============================================================================*/

USE ROLE SYSADMIN;
USE DATABASE CALITP_PROD;
USE SCHEMA RAW;

-- ============================================================================
-- GTFS Schedule Streams
-- ============================================================================

-- Routes change stream
CREATE STREAM IF NOT EXISTS GTFS_SCHEDULE_ROUTES_STREAM
    ON TABLE GTFS_SCHEDULE_ROUTES
    APPEND_ONLY = FALSE
    SHOW_INITIAL_ROWS = FALSE
    COMMENT = 'CDC stream for GTFS routes changes
              Captures inserts, updates, and deletes on GTFS routes.
              Used to propagate route changes to downstream marts.
              Metadata columns: METADATA$ACTION, METADATA$ISUPDATE, METADATA$ROW_ID';

-- ============================================================================
-- GTFS Realtime Streams
-- ============================================================================

-- Vehicle positions change stream
CREATE STREAM IF NOT EXISTS GTFS_RT_VEHICLE_POSITIONS_STREAM
    ON TABLE GTFS_RT_VEHICLE_POSITIONS
    APPEND_ONLY = FALSE
    SHOW_INITIAL_ROWS = FALSE
    COMMENT = 'CDC stream for GTFS realtime vehicle positions
              Captures vehicle position updates and changes.
              High volume stream - used for realtime aggregations.
              Metadata columns: METADATA$ACTION, METADATA$ISUPDATE, METADATA$ROW_ID';

-- Trip updates change stream
CREATE STREAM IF NOT EXISTS GTFS_RT_TRIP_UPDATES_STREAM
    ON TABLE GTFS_RT_TRIP_UPDATES
    APPEND_ONLY = FALSE
    SHOW_INITIAL_ROWS = FALSE
    COMMENT = 'CDC stream for GTFS realtime trip updates
              Captures trip prediction updates and schedule deviations.
              Used for delay analytics and SLA monitoring.
              Metadata columns: METADATA$ACTION, METADATA$ISUPDATE, METADATA$ROW_ID';

-- ============================================================================
-- Payment Streams
-- ============================================================================

-- Rides transaction change stream
CREATE STREAM IF NOT EXISTS PAYMENTS_RIDES_STREAM
    ON TABLE PAYMENTS_RIDES
    APPEND_ONLY = FALSE
    SHOW_INITIAL_ROWS = FALSE
    COMMENT = 'CDC stream for payment rides transactions
              Captures new rides, updates (refunds), and cancellations.
              Used for payment reconciliation and settlement processing.
              Highly sensitive PII data.
              Metadata columns: METADATA$ACTION, METADATA$ISUPDATE, METADATA$ROW_ID';

-- Payment authorizations change stream
CREATE STREAM IF NOT EXISTS PAYMENTS_AUTHORIZATIONS_STREAM
    ON TABLE PAYMENTS_AUTHORIZATIONS
    APPEND_ONLY = FALSE
    SHOW_INITIAL_ROWS = FALSE
    COMMENT = 'CDC stream for payment authorization records
              Captures payment auth requests and responses.
              Used for fraud detection and compliance monitoring.
              Highly sensitive PII data.
              Metadata columns: METADATA$ACTION, METADATA$ISUPDATE, METADATA$ROW_ID';

-- ============================================================================
-- Airtable Metadata Streams
-- ============================================================================

-- GTFS datasets change stream
CREATE STREAM IF NOT EXISTS AIRTABLE_GTFS_DATASETS_STREAM
    ON TABLE AIRTABLE_GTFS_DATASETS
    APPEND_ONLY = FALSE
    SHOW_INITIAL_ROWS = FALSE
    COMMENT = 'CDC stream for Airtable GTFS dataset registry
              Captures dataset metadata changes and new dataset registrations.
              Used for dataset quality tracking and version management.
              Metadata columns: METADATA$ACTION, METADATA$ISUPDATE, METADATA$ROW_ID';

-- Organizations change stream
CREATE STREAM IF NOT EXISTS AIRTABLE_ORGANIZATIONS_STREAM
    ON TABLE AIRTABLE_ORGANIZATIONS
    APPEND_ONLY = FALSE
    SHOW_INITIAL_ROWS = FALSE
    COMMENT = 'CDC stream for Airtable organizations
              Captures organization metadata and attribute changes.
              Used for maintaining master data accuracy.
              Metadata columns: METADATA$ACTION, METADATA$ISUPDATE, METADATA$ROW_ID';

-- ============================================================================
-- Summary
-- ============================================================================
-- Created 7 CDC streams in CALITP_PROD.RAW:
--
-- GTFS Schedule Streams (1):
--   - GTFS_SCHEDULE_ROUTES_STREAM
--
-- GTFS Realtime Streams (2):
--   - GTFS_RT_VEHICLE_POSITIONS_STREAM
--   - GTFS_RT_TRIP_UPDATES_STREAM
--
-- Payment Streams (2):
--   - PAYMENTS_RIDES_STREAM
--   - PAYMENTS_AUTHORIZATIONS_STREAM
--
-- Airtable Metadata Streams (2):
--   - AIRTABLE_GTFS_DATASETS_STREAM
--   - AIRTABLE_ORGANIZATIONS_STREAM
--
-- Stream Features:
--   - APPEND_ONLY = FALSE: Capture all DML operations
--   - SHOW_INITIAL_ROWS = FALSE: Skip historical data
--   - Metadata columns track changes: ACTION, ISUPDATE, ROW_ID
--
-- Usage Notes:
--   1. Streams track changes since last consumption
--   2. Use in tasks or stored procedures for processing
--   3. Each stream consumption advances the offset
--   4. SELECT from stream gets changes since last read
--   5. Once consumed, changes are no longer readable
--
-- Example query to consume stream:
--   SELECT * FROM GTFS_SCHEDULE_ROUTES_STREAM
--   WHERE METADATA$ACTION = 'INSERT'
--   OR (METADATA$ACTION = 'DELETE' AND METADATA$ISUPDATE = TRUE);
--
-- Retention:
--   Streams retain changes for 14 days (database retention period)
--   For longer retention, use COPY INTO for archival
--
-- Next steps: Run 10_tasks/create_tasks.sql
