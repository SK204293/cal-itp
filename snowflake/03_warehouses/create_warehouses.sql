/*==============================================================================
  Cal-ITP Snowflake Warehouse Setup

  Purpose: Create compute warehouses for different workload types
  Warehouses:
    - LOADING_WH: Snowpipe and data ingestion
    - TRANSFORM_WH: dbt production transformations
    - TRANSFORM_DEV_WH: dbt development environment
    - ANALYTICS_WH: Tableau and BI queries
    - ADMIN_WH: Administrative and monitoring tasks

  Prerequisites: Execute after 02_schemas/create_schemas.sql

  Author: Cal-ITP Data Infrastructure Team
  Created: 2026-02-21
  Last Modified: 2026-02-21
==============================================================================*/

USE ROLE SYSADMIN;
USE DATABASE CALITP_PROD;

-- ============================================================================
-- LOADING_WH: Snowpipe and Data Ingestion
-- ============================================================================
CREATE WAREHOUSE IF NOT EXISTS LOADING_WH
    WAREHOUSE_SIZE = SMALL
    MAX_CLUSTER_COUNT = 1
    MIN_CLUSTER_COUNT = 1
    SCALING_POLICY = STANDARD
    AUTO_SUSPEND = 60
    AUTO_RESUME = TRUE
    INITIALLY_SUSPENDED = FALSE
    COMMENT = 'Snowpipe and data loading warehouse
              Purpose: Handle continuous Snowpipe ingestion and initial data loads
              Size: SMALL (1 credit/hour)
              Auto-suspend: 60 seconds (cost optimization for bursty workload)
              Clusters: 1 (fixed)';

GRANT OWNERSHIP ON WAREHOUSE LOADING_WH TO ROLE SYSADMIN;

-- ============================================================================
-- TRANSFORM_WH: Production dbt Transformations
-- ============================================================================
CREATE WAREHOUSE IF NOT EXISTS TRANSFORM_WH
    WAREHOUSE_SIZE = MEDIUM
    MAX_CLUSTER_COUNT = 3
    MIN_CLUSTER_COUNT = 1
    SCALING_POLICY = STANDARD
    AUTO_SUSPEND = 120
    AUTO_RESUME = TRUE
    INITIALLY_SUSPENDED = FALSE
    COMMENT = 'Production dbt transformation warehouse
              Purpose: Execute dbt models and data transformations
              Size: MEDIUM (2 credits/hour)
              Auto-suspend: 120 seconds
              Clusters: 1-3 (auto-scaling for workload variability)
              Suitable for daily overnight batch transformations and ad-hoc analysis';

GRANT OWNERSHIP ON WAREHOUSE TRANSFORM_WH TO ROLE SYSADMIN;

-- ============================================================================
-- TRANSFORM_DEV_WH: Development dbt Environment
-- ============================================================================
CREATE WAREHOUSE IF NOT EXISTS TRANSFORM_DEV_WH
    WAREHOUSE_SIZE = XSMALL
    MAX_CLUSTER_COUNT = 1
    MIN_CLUSTER_COUNT = 1
    SCALING_POLICY = STANDARD
    AUTO_SUSPEND = 60
    AUTO_RESUME = TRUE
    INITIALLY_SUSPENDED = FALSE
    COMMENT = 'Development dbt transformation warehouse
              Purpose: Support dbt development and testing
              Size: XSMALL (1 credit/hour)
              Auto-suspend: 60 seconds (cost optimization)
              Clusters: 1 (fixed)
              Used by analytics engineers during development cycles';

GRANT OWNERSHIP ON WAREHOUSE TRANSFORM_DEV_WH TO ROLE SYSADMIN;

-- ============================================================================
-- ANALYTICS_WH: Tableau and BI Workload
-- ============================================================================
CREATE WAREHOUSE IF NOT EXISTS ANALYTICS_WH
    WAREHOUSE_SIZE = MEDIUM
    MAX_CLUSTER_COUNT = 4
    MIN_CLUSTER_COUNT = 1
    SCALING_POLICY = ECONOMY
    AUTO_SUSPEND = 300
    AUTO_RESUME = TRUE
    INITIALLY_SUSPENDED = FALSE
    COMMENT = 'Tableau and business intelligence warehouse
              Purpose: Support interactive BI tools and ad-hoc analysis
              Size: MEDIUM (2 credits/hour per cluster)
              Auto-suspend: 300 seconds (5 minutes for interactive workload)
              Clusters: 1-4 (ECONOMY mode, scales for concurrent users)
              Optimized for concurrent query performance';

GRANT OWNERSHIP ON WAREHOUSE ANALYTICS_WH TO ROLE SYSADMIN;

-- ============================================================================
-- ADMIN_WH: Administrative and Monitoring
-- ============================================================================
CREATE WAREHOUSE IF NOT EXISTS ADMIN_WH
    WAREHOUSE_SIZE = XSMALL
    MAX_CLUSTER_COUNT = 1
    MIN_CLUSTER_COUNT = 1
    SCALING_POLICY = STANDARD
    AUTO_SUSPEND = 60
    AUTO_RESUME = TRUE
    INITIALLY_SUSPENDED = FALSE
    COMMENT = 'Administrative and monitoring warehouse
              Purpose: Execute admin tasks, monitoring queries, and alerts
              Size: XSMALL (1 credit/hour)
              Auto-suspend: 60 seconds
              Clusters: 1 (fixed)
              Used for system monitoring and maintenance tasks';

GRANT OWNERSHIP ON WAREHOUSE ADMIN_WH TO ROLE SYSADMIN;

-- ============================================================================
-- Summary
-- ============================================================================
-- Created 5 warehouses:
--
-- 1. LOADING_WH (SMALL, 1-cluster)
--    - Snowpipe ingestion, data loading
--    - 60 second auto-suspend
--
-- 2. TRANSFORM_WH (MEDIUM, 1-3 clusters)
--    - dbt production transformations
--    - 120 second auto-suspend
--    - Auto-scaling for batch workloads
--
-- 3. TRANSFORM_DEV_WH (XSMALL, 1-cluster)
--    - dbt development and testing
--    - 60 second auto-suspend
--    - Cost-optimized for development
--
-- 4. ANALYTICS_WH (MEDIUM, 1-4 clusters)
--    - Tableau and BI queries
--    - 300 second auto-suspend (5 min)
--    - ECONOMY mode for concurrent users
--
-- 5. ADMIN_WH (XSMALL, 1-cluster)
--    - Administrative tasks and monitoring
--    - 60 second auto-suspend
--
-- Cost Optimization Strategy:
--   - Use ECONOMY scaling for multi-user workloads (ANALYTICS_WH)
--   - Use STANDARD scaling for scheduled batch jobs (TRANSFORM_WH)
--   - Use short auto-suspend timers for infrequent workloads
--   - Transient schemas reduce warehouse size needs
--
-- Next steps: Run 04_roles/create_roles.sql
