/*==============================================================================
  Cal-ITP Snowflake Database Setup

  Purpose: Create primary databases for the Cal-ITP Transit Data Platform
  Database instances: CALITP_PROD, CALITP_DEV, CALITP_STAGING

  Prerequisites: Execute as SYSADMIN or ACCOUNTADMIN role

  Author: Cal-ITP Data Infrastructure Team
  Created: 2026-02-21
  Last Modified: 2026-02-21
==============================================================================*/

-- Use ACCOUNTADMIN role to create databases
USE ROLE ACCOUNTADMIN;

-- ============================================================================
-- Production Database
-- ============================================================================
CREATE DATABASE IF NOT EXISTS CALITP_PROD
    DATA_RETENTION_TIME_IN_DAYS = 14
    MAX_DATA_EXTENSION_TIME_IN_DAYS = 0
    COMMENT = 'Cal-ITP Transit Data Platform - Production Database
              Contains all production data pipelines, warehouses, and analytics.
              Data retention: 14 days for Time Travel and fail-safe recovery.'
    EDITION = STANDARD;

GRANT OWNERSHIP ON DATABASE CALITP_PROD TO ROLE ACCOUNTADMIN;
GRANT USAGE ON DATABASE CALITP_PROD TO ROLE SYSADMIN;

-- ============================================================================
-- Development Database
-- ============================================================================
CREATE DATABASE IF NOT EXISTS CALITP_DEV
    DATA_RETENTION_TIME_IN_DAYS = 1
    MAX_DATA_EXTENSION_TIME_IN_DAYS = 0
    COMMENT = 'Cal-ITP Transit Data Platform - Development Database
              Used for development, testing, and experimentation.
              Data retention: 1 day to minimize storage costs.'
    EDITION = STANDARD;

GRANT OWNERSHIP ON DATABASE CALITP_DEV TO ROLE ACCOUNTADMIN;
GRANT USAGE ON DATABASE CALITP_DEV TO ROLE SYSADMIN;

-- ============================================================================
-- Staging/QA Database
-- ============================================================================
CREATE DATABASE IF NOT EXISTS CALITP_STAGING
    DATA_RETENTION_TIME_IN_DAYS = 7
    MAX_DATA_EXTENSION_TIME_IN_DAYS = 0
    COMMENT = 'Cal-ITP Transit Data Platform - Staging/QA Database
              Used for pre-production validation and quality assurance testing.
              Data retention: 7 days to support integration testing cycles.'
    EDITION = STANDARD;

GRANT OWNERSHIP ON DATABASE CALITP_STAGING TO ROLE ACCOUNTADMIN;
GRANT USAGE ON DATABASE CALITP_STAGING TO ROLE SYSADMIN;

-- ============================================================================
-- Summary
-- ============================================================================
-- Created databases:
--   CALITP_PROD    - Production (14 day retention)
--   CALITP_DEV     - Development (1 day retention)
--   CALITP_STAGING - Staging/QA (7 day retention)
--
-- Next steps: Run 02_schemas/create_schemas.sql
