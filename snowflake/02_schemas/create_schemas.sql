/*==============================================================================
  Cal-ITP Snowflake Schema Setup

  Purpose: Create schema structure across all Cal-ITP databases
  Creates 12 schemas in each database:
    - RAW: Snowpipe ingestion layer
    - STAGING: dbt staging views (transient)
    - INTERMEDIATE: dbt intermediate transformations (transient)
    - MART_GTFS: GTFS schedule fact and dimension tables
    - MART_GTFS_RT: GTFS realtime fact and dimension tables
    - MART_PAYMENTS: Payment and Littlepay data marts
    - MART_AIRTABLE: Airtable metadata and master data
    - MART_TRANSIT_DATABASE: NTD and Transit Database integration
    - MART_ELAVON: Elavon payment processing data
    - MART_BENEFITS: Benefits and eligibility data marts
    - MART_SHARED: Shared dimensions across all marts
    - ANALYTICS: Tableau semantic layer and BI views
    - SNAPSHOTS: dbt Slowly Changing Dimension Type 2 tables
    - ADMIN: User access controls and monitoring tables

  Prerequisites: Execute after 01_databases/create_databases.sql

  Author: Cal-ITP Data Infrastructure Team
  Created: 2026-02-21
  Last Modified: 2026-02-21
==============================================================================*/

USE ROLE SYSADMIN;

-- ============================================================================
-- CALITP_PROD Schemas
-- ============================================================================
USE DATABASE CALITP_PROD;

-- Raw Data Ingestion Schema
CREATE SCHEMA IF NOT EXISTS RAW
    COMMENT = 'Raw data ingestion layer - Direct output from Snowpipe
              Contains unmodified data from all source systems.
              Populated by Snowpipe continuous ingestion from S3 staging.';

-- dbt Staging Layer (Transient for cost optimization)
CREATE SCHEMA IF NOT EXISTS STAGING
    DATA_RETENTION_TIME_IN_DAYS = 1
    TRANSIENT = TRUE
    COMMENT = 'dbt staging views and transformations (transient)
              Lightweight transformations and data cleansing.
              Automatically cleaned up after 1 day.';

-- dbt Intermediate Transformations (Transient)
CREATE SCHEMA IF NOT EXISTS INTERMEDIATE
    DATA_RETENTION_TIME_IN_DAYS = 1
    TRANSIENT = TRUE
    COMMENT = 'dbt intermediate transformation tables (transient)
              Complex multi-step transformations combining multiple sources.
              Automatically cleaned up after 1 day.';

-- GTFS Schedule Data Mart
CREATE SCHEMA IF NOT EXISTS MART_GTFS
    COMMENT = 'GTFS Schedule fact and dimension tables
              Contains authoritative GTFS schedule data:
                - Routes, stops, trips, stop times, calendar
                - Agency information, fare rules
              Supports transit schedule analysis and planning.';

-- GTFS Realtime Data Mart
CREATE SCHEMA IF NOT EXISTS MART_GTFS_RT
    COMMENT = 'GTFS Realtime fact and dimension tables
              Contains realtime transit data:
                - Vehicle positions, trip updates, service alerts
                - Feed health metrics and data quality indicators
              Updated with 15-minute latency.';

-- Payments and Littlepay Data Mart
CREATE SCHEMA IF NOT EXISTS MART_PAYMENTS
    COMMENT = 'Payment and Littlepay transaction data mart
              Contains payment processing and transaction data:
                - Rides, authorizations, settlements, refunds
                - Payment method information and reconciliation
              PII and payment data handled with masking policies.';

-- Airtable Metadata Data Mart
CREATE SCHEMA IF NOT EXISTS MART_AIRTABLE
    COMMENT = 'Airtable metadata and master data mart
              Contains master reference data from Airtable:
                - Organization and service definitions
                - GTFS dataset registry and quality tracking
                - Data quality issues and observations
              Source of truth for Cal-ITP operational metadata.';

-- NTD and Transit Database Integration Mart
CREATE SCHEMA IF NOT EXISTS MART_TRANSIT_DATABASE
    COMMENT = 'NTD and Transit Database integration mart
              Contains National Transit Database and reference data:
                - Transit agency hierarchy and classifications
                - Service type definitions and mapping
                - Reporting period definitions
              Supports regulatory reporting and analysis.';

-- Elavon Payment Processing Mart
CREATE SCHEMA IF NOT EXISTS MART_ELAVON
    COMMENT = 'Elavon payment processing data mart
              Contains Elavon payment processor data:
                - Transaction processing records
                - Settlement and reconciliation data
                - Processor-specific KPIs and metrics
              Handles PII with column-level masking policies.';

-- Benefits and Eligibility Data Mart
CREATE SCHEMA IF NOT EXISTS MART_BENEFITS
    COMMENT = 'Benefits and eligibility data mart
              Contains benefits and program eligibility data:
                - Benefit program definitions and rules
                - Eligibility determination records
                - Benefit enrollment and participation
              Highly sensitive PII data with strict masking.';

-- Shared Dimensions Mart
CREATE SCHEMA IF NOT EXISTS MART_SHARED
    COMMENT = 'Shared dimensions across all data marts
              Contains conformed dimensions used across multiple marts:
                - Date dimensions and calendars
                - Organization and geography hierarchies
                - Service classifications and mappings
              Single source of truth for dimension management.';

-- Analytics and BI Views
CREATE SCHEMA IF NOT EXISTS ANALYTICS
    COMMENT = 'Tableau semantic layer and business intelligence views
              Contains user-facing analytics tables and views:
                - Key performance indicators and dashboards
                - Pre-aggregated summary tables for BI tools
                - Tableau data source layer
              Optimized for query performance and ease of use.';

-- dbt Snapshots (SCD Type 2)
CREATE SCHEMA IF NOT EXISTS SNAPSHOTS
    COMMENT = 'dbt Slowly Changing Dimension Type 2 snapshots
              Contains historical views of slowly changing entities:
                - Route, stop, and organization changes over time
                - Effective date and current flag tracking
              Enables temporal analysis and change tracking.';

-- Admin and Monitoring Schema
CREATE SCHEMA IF NOT EXISTS ADMIN
    COMMENT = 'User access controls and monitoring tables
              Contains administrative functions:
                - Role and permission documentation
                - Data quality monitoring and alerts
                - Pipeline execution logs and metrics
                - Credit usage and cost tracking
              Restricted to ADMIN role access.';

-- ============================================================================
-- CALITP_DEV Schemas
-- ============================================================================
USE DATABASE CALITP_DEV;

CREATE SCHEMA IF NOT EXISTS RAW
    COMMENT = 'Raw data ingestion layer - Direct output from Snowpipe (DEV)';

CREATE SCHEMA IF NOT EXISTS STAGING
    DATA_RETENTION_TIME_IN_DAYS = 1
    TRANSIENT = TRUE
    COMMENT = 'dbt staging views and transformations (transient) (DEV)';

CREATE SCHEMA IF NOT EXISTS INTERMEDIATE
    DATA_RETENTION_TIME_IN_DAYS = 1
    TRANSIENT = TRUE
    COMMENT = 'dbt intermediate transformation tables (transient) (DEV)';

CREATE SCHEMA IF NOT EXISTS MART_GTFS
    COMMENT = 'GTFS Schedule fact and dimension tables (DEV)';

CREATE SCHEMA IF NOT EXISTS MART_GTFS_RT
    COMMENT = 'GTFS Realtime fact and dimension tables (DEV)';

CREATE SCHEMA IF NOT EXISTS MART_PAYMENTS
    COMMENT = 'Payment and Littlepay transaction data mart (DEV)';

CREATE SCHEMA IF NOT EXISTS MART_AIRTABLE
    COMMENT = 'Airtable metadata and master data mart (DEV)';

CREATE SCHEMA IF NOT EXISTS MART_TRANSIT_DATABASE
    COMMENT = 'NTD and Transit Database integration mart (DEV)';

CREATE SCHEMA IF NOT EXISTS MART_ELAVON
    COMMENT = 'Elavon payment processing data mart (DEV)';

CREATE SCHEMA IF NOT EXISTS MART_BENEFITS
    COMMENT = 'Benefits and eligibility data mart (DEV)';

CREATE SCHEMA IF NOT EXISTS MART_SHARED
    COMMENT = 'Shared dimensions across all data marts (DEV)';

CREATE SCHEMA IF NOT EXISTS ANALYTICS
    COMMENT = 'Tableau semantic layer and business intelligence views (DEV)';

CREATE SCHEMA IF NOT EXISTS SNAPSHOTS
    COMMENT = 'dbt Slowly Changing Dimension Type 2 snapshots (DEV)';

CREATE SCHEMA IF NOT EXISTS ADMIN
    COMMENT = 'User access controls and monitoring tables (DEV)';

-- ============================================================================
-- CALITP_STAGING Schemas
-- ============================================================================
USE DATABASE CALITP_STAGING;

CREATE SCHEMA IF NOT EXISTS RAW
    COMMENT = 'Raw data ingestion layer - Direct output from Snowpipe (STAGING)';

CREATE SCHEMA IF NOT EXISTS STAGING
    DATA_RETENTION_TIME_IN_DAYS = 1
    TRANSIENT = TRUE
    COMMENT = 'dbt staging views and transformations (transient) (STAGING)';

CREATE SCHEMA IF NOT EXISTS INTERMEDIATE
    DATA_RETENTION_TIME_IN_DAYS = 1
    TRANSIENT = TRUE
    COMMENT = 'dbt intermediate transformation tables (transient) (STAGING)';

CREATE SCHEMA IF NOT EXISTS MART_GTFS
    COMMENT = 'GTFS Schedule fact and dimension tables (STAGING)';

CREATE SCHEMA IF NOT EXISTS MART_GTFS_RT
    COMMENT = 'GTFS Realtime fact and dimension tables (STAGING)';

CREATE SCHEMA IF NOT EXISTS MART_PAYMENTS
    COMMENT = 'Payment and Littlepay transaction data mart (STAGING)';

CREATE SCHEMA IF NOT EXISTS MART_AIRTABLE
    COMMENT = 'Airtable metadata and master data mart (STAGING)';

CREATE SCHEMA IF NOT EXISTS MART_TRANSIT_DATABASE
    COMMENT = 'NTD and Transit Database integration mart (STAGING)';

CREATE SCHEMA IF NOT EXISTS MART_ELAVON
    COMMENT = 'Elavon payment processing data mart (STAGING)';

CREATE SCHEMA IF NOT EXISTS MART_BENEFITS
    COMMENT = 'Benefits and eligibility data mart (STAGING)';

CREATE SCHEMA IF NOT EXISTS MART_SHARED
    COMMENT = 'Shared dimensions across all data marts (STAGING)';

CREATE SCHEMA IF NOT EXISTS ANALYTICS
    COMMENT = 'Tableau semantic layer and business intelligence views (STAGING)';

CREATE SCHEMA IF NOT EXISTS SNAPSHOTS
    COMMENT = 'dbt Slowly Changing Dimension Type 2 snapshots (STAGING)';

CREATE SCHEMA IF NOT EXISTS ADMIN
    COMMENT = 'User access controls and monitoring tables (STAGING)';

-- ============================================================================
-- Summary
-- ============================================================================
-- Created 13 schemas in each of 3 databases:
--   CALITP_PROD, CALITP_DEV, CALITP_STAGING
--
-- Schema Overview:
--   RAW                   - Snowpipe ingestion (persistent)
--   STAGING               - dbt staging layer (transient, 1 day)
--   INTERMEDIATE          - dbt intermediate (transient, 1 day)
--   MART_GTFS             - GTFS schedule data
--   MART_GTFS_RT          - GTFS realtime data
--   MART_PAYMENTS         - Payment transactions
--   MART_AIRTABLE         - Airtable metadata
--   MART_TRANSIT_DATABASE - NTD and transit data
--   MART_ELAVON           - Elavon payment processor
--   MART_BENEFITS         - Benefits and eligibility
--   MART_SHARED           - Shared dimensions
--   ANALYTICS             - BI and tableau views
--   SNAPSHOTS             - SCD Type 2 tables
--   ADMIN                 - Administrative functions
--
-- Next steps: Run 03_warehouses/create_warehouses.sql
