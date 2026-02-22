/*==============================================================================
  Cal-ITP Snowflake External Stages Setup

  Purpose: Create external stages pointing to S3 data locations
  Stages:
    - GTFS_SCHEDULE_STAGE: GTFS schedule data
    - GTFS_RT_VEHICLE_POSITIONS_STAGE: Vehicle position realtime data
    - GTFS_RT_TRIP_UPDATES_STAGE: Trip update realtime data
    - GTFS_RT_SERVICE_ALERTS_STAGE: Service alert realtime data
    - AIRTABLE_STAGE: Airtable metadata and master data
    - PAYMENTS_STAGE: Payment transaction data
    - TRANSIT_DATABASE_STAGE: NTD and transit database data
    - ELAVON_STAGE: Elavon payment processor data
    - BENEFITS_STAGE: Benefits and eligibility data

  Prerequisites:
    - Storage integration created (05_storage_integration/create_storage_integration.sql)
    - File formats created (06_file_formats/create_file_formats.sql)

  Author: Cal-ITP Data Infrastructure Team
  Created: 2026-02-21
  Last Modified: 2026-02-21
==============================================================================*/

USE ROLE SYSADMIN;
USE DATABASE CALITP_PROD;
USE SCHEMA RAW;

-- ============================================================================
-- GTFS Schedule Data Stage
-- ============================================================================
CREATE STAGE IF NOT EXISTS GTFS_SCHEDULE_STAGE
    URL = 's3://calitp-data-staged/gtfs_schedule/'
    STORAGE_INTEGRATION = S3_CALITP_INTEGRATION
    FILE_FORMAT = (TYPE = PARQUET)
    COMMENT = 'GTFS schedule data from S3
              Parquet format. Contains routes, stops, trips, stop_times,
              calendar, shapes, fare rules, transfers data.
              Updated daily from regional GTFS feeds.';

-- ============================================================================
-- GTFS Realtime Vehicle Positions Stage
-- ============================================================================
CREATE STAGE IF NOT EXISTS GTFS_RT_VEHICLE_POSITIONS_STAGE
    URL = 's3://calitp-data-staged/gtfs_rt/vehicle_positions/'
    STORAGE_INTEGRATION = S3_CALITP_INTEGRATION
    FILE_FORMAT = (TYPE = PARQUET)
    COMMENT = 'GTFS realtime vehicle position data from S3
              Parquet format. Contains current vehicle locations,
              speeds, and bearing information.
              Updated with 15 second latency from realtime feeds.';

-- ============================================================================
-- GTFS Realtime Trip Updates Stage
-- ============================================================================
CREATE STAGE IF NOT EXISTS GTFS_RT_TRIP_UPDATES_STAGE
    URL = 's3://calitp-data-staged/gtfs_rt/trip_updates/'
    STORAGE_INTEGRATION = S3_CALITP_INTEGRATION
    FILE_FORMAT = (TYPE = PARQUET)
    COMMENT = 'GTFS realtime trip update data from S3
              Parquet format. Contains arrival/departure time predictions,
              delay information, and schedule deviation.
              Updated with 30 second latency from realtime feeds.';

-- ============================================================================
-- GTFS Realtime Service Alerts Stage
-- ============================================================================
CREATE STAGE IF NOT EXISTS GTFS_RT_SERVICE_ALERTS_STAGE
    URL = 's3://calitp-data-staged/gtfs_rt/service_alerts/'
    STORAGE_INTEGRATION = S3_CALITP_INTEGRATION
    FILE_FORMAT = (TYPE = PARQUET)
    COMMENT = 'GTFS realtime service alert data from S3
              Parquet format. Contains service disruptions,
              alerts, and special notices.
              Updated as alerts are issued from realtime feeds.';

-- ============================================================================
-- Airtable Metadata Stage
-- ============================================================================
CREATE STAGE IF NOT EXISTS AIRTABLE_STAGE
    URL = 's3://calitp-data-staged/airtable/'
    STORAGE_INTEGRATION = S3_CALITP_INTEGRATION
    FILE_FORMAT = (TYPE = JSON)
    COMMENT = 'Airtable metadata and master data from S3
              JSON format. Contains organizations, services,
              GTFS dataset registry, and quality issues.
              Source of truth for Cal-ITP operational metadata.
              Updated daily from Airtable API.';

-- ============================================================================
-- Payment Transaction Data Stage
-- ============================================================================
CREATE STAGE IF NOT EXISTS PAYMENTS_STAGE
    URL = 's3://calitp-data-staged/payments/'
    STORAGE_INTEGRATION = S3_CALITP_INTEGRATION
    FILE_FORMAT = (TYPE = PARQUET)
    COMMENT = 'Payment transaction data from S3
              Parquet format. Contains rides, authorizations,
              settlements, and refunds from Littlepay.
              PII and sensitive payment data.
              Updated continuously from payment processor.';

-- ============================================================================
-- Transit Database (NTD) Data Stage
-- ============================================================================
CREATE STAGE IF NOT EXISTS TRANSIT_DATABASE_STAGE
    URL = 's3://calitp-data-staged/transit_database/'
    STORAGE_INTEGRATION = S3_CALITP_INTEGRATION
    FILE_FORMAT = (TYPE = PARQUET)
    COMMENT = 'National Transit Database and reference data from S3
              Parquet format. Contains NTD submissions,
              agency hierarchies, and service classifications.
              Updated monthly with NTD reporting periods.';

-- ============================================================================
-- Elavon Payment Processor Data Stage
-- ============================================================================
CREATE STAGE IF NOT EXISTS ELAVON_STAGE
    URL = 's3://calitp-data-staged/elavon/'
    STORAGE_INTEGRATION = S3_CALITP_INTEGRATION
    FILE_FORMAT = (TYPE = PARQUET)
    COMMENT = 'Elavon payment processor data from S3
              Parquet format. Contains transaction processing records,
              settlements, and reconciliation data.
              PII and sensitive payment data.
              Updated daily from Elavon processor.';

-- ============================================================================
-- Benefits and Eligibility Data Stage
-- ============================================================================
CREATE STAGE IF NOT EXISTS BENEFITS_STAGE
    URL = 's3://calitp-data-staged/benefits/'
    STORAGE_INTEGRATION = S3_CALITP_INTEGRATION
    FILE_FORMAT = (TYPE = PARQUET)
    COMMENT = 'Benefits and eligibility data from S3
              Parquet format. Contains benefit program definitions,
              eligibility records, and enrollment data.
              Highly sensitive PII data.
              Updated as benefits are processed.';

-- ============================================================================
-- Grant Stage Access
-- ============================================================================
GRANT USAGE ON STAGE GTFS_SCHEDULE_STAGE TO ROLE DATA_ENGINEER;
GRANT USAGE ON STAGE GTFS_RT_VEHICLE_POSITIONS_STAGE TO ROLE DATA_ENGINEER;
GRANT USAGE ON STAGE GTFS_RT_TRIP_UPDATES_STAGE TO ROLE DATA_ENGINEER;
GRANT USAGE ON STAGE GTFS_RT_SERVICE_ALERTS_STAGE TO ROLE DATA_ENGINEER;
GRANT USAGE ON STAGE AIRTABLE_STAGE TO ROLE DATA_ENGINEER;
GRANT USAGE ON STAGE PAYMENTS_STAGE TO ROLE DATA_ENGINEER;
GRANT USAGE ON STAGE TRANSIT_DATABASE_STAGE TO ROLE DATA_ENGINEER;
GRANT USAGE ON STAGE ELAVON_STAGE TO ROLE DATA_ENGINEER;
GRANT USAGE ON STAGE BENEFITS_STAGE TO ROLE DATA_ENGINEER;

GRANT USAGE ON STAGE GTFS_SCHEDULE_STAGE TO ROLE AIRFLOW_ROLE;
GRANT USAGE ON STAGE GTFS_RT_VEHICLE_POSITIONS_STAGE TO ROLE AIRFLOW_ROLE;
GRANT USAGE ON STAGE GTFS_RT_TRIP_UPDATES_STAGE TO ROLE AIRFLOW_ROLE;
GRANT USAGE ON STAGE GTFS_RT_SERVICE_ALERTS_STAGE TO ROLE AIRFLOW_ROLE;
GRANT USAGE ON STAGE AIRTABLE_STAGE TO ROLE AIRFLOW_ROLE;
GRANT USAGE ON STAGE PAYMENTS_STAGE TO ROLE AIRFLOW_ROLE;
GRANT USAGE ON STAGE TRANSIT_DATABASE_STAGE TO ROLE AIRFLOW_ROLE;
GRANT USAGE ON STAGE ELAVON_STAGE TO ROLE AIRFLOW_ROLE;
GRANT USAGE ON STAGE BENEFITS_STAGE TO ROLE AIRFLOW_ROLE;

-- ============================================================================
-- Summary
-- ============================================================================
-- Created 9 external stages in CALITP_PROD.RAW:
--
-- GTFS Schedule Data:
--   GTFS_SCHEDULE_STAGE -> s3://calitp-data-staged/gtfs_schedule/
--
-- GTFS Realtime Data:
--   GTFS_RT_VEHICLE_POSITIONS_STAGE -> s3://calitp-data-staged/gtfs_rt/vehicle_positions/
--   GTFS_RT_TRIP_UPDATES_STAGE -> s3://calitp-data-staged/gtfs_rt/trip_updates/
--   GTFS_RT_SERVICE_ALERTS_STAGE -> s3://calitp-data-staged/gtfs_rt/service_alerts/
--
-- Metadata and Reference Data:
--   AIRTABLE_STAGE -> s3://calitp-data-staged/airtable/
--   TRANSIT_DATABASE_STAGE -> s3://calitp-data-staged/transit_database/
--
-- Payment and Financial Data:
--   PAYMENTS_STAGE -> s3://calitp-data-staged/payments/
--   ELAVON_STAGE -> s3://calitp-data-staged/elavon/
--   BENEFITS_STAGE -> s3://calitp-data-staged/benefits/
--
-- File Formats:
--   Most stages: PARQUET (Snappy compressed)
--   AIRTABLE_STAGE: JSON (with outer array stripping)
--
-- Granted to: DATA_ENGINEER, AIRFLOW_ROLE
--
-- Next steps: Run 08_pipes/create_pipes.sql
