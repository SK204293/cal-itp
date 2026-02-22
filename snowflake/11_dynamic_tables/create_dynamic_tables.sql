/*==============================================================================
  Cal-ITP Snowflake Dynamic Tables Setup

  Purpose: Create dynamic tables for automated incremental materialization
  Dynamic tables continuously maintain aggregations with specified refresh latency

  Dynamic Tables:
    - FCT_DAILY_RIDERSHIP: Daily ridership aggregation (10 min lag)
    - FCT_RT_FEED_SUMMARY: Realtime feed quality summary (5 min lag)
    - FCT_VEHICLE_POSITIONS_HOURLY: Hourly vehicle statistics (15 min lag)

  Features:
    - TARGET_LAG: Defines acceptable staleness
    - Automatic incremental refresh
    - Handles dependencies between dynamic tables
    - Built-in error handling and restart logic

  Prerequisites:
    - Fact and dimension tables created in MART schemas
    - Execute after 10_tasks/create_tasks.sql

  Author: Cal-ITP Data Infrastructure Team
  Created: 2026-02-21
  Last Modified: 2026-02-21

  References:
    - Dynamic Tables: https://docs.snowflake.com/en/user-guide/dynamic-tables.html
    - Dynamic Table Latency: https://docs.snowflake.com/en/user-guide/dynamic-tables-refresh.html
==============================================================================*/

USE ROLE SYSADMIN;
USE DATABASE CALITP_PROD;

-- ============================================================================
-- Dynamic Table: Daily Ridership Aggregation
-- ============================================================================
CREATE OR REPLACE DYNAMIC TABLE FCT_DAILY_RIDERSHIP
    TARGET_LAG = '10 minutes'
    WAREHOUSE = ANALYTICS_WH
    COMMENT = 'Daily ridership aggregation dynamic table
              Aggregates ride counts by service date, operator, and route.
              Updated continuously with 10 minute maximum latency.
              Supports operational dashboards and performance reporting.
              Source: MART_PAYMENTS.FCT_RIDES'
    AS
    SELECT
        SERVICE_DATE,
        OPERATOR_ID,
        OPERATOR_NAME,
        ROUTE_ID,
        ROUTE_NAME,
        DIRECTION_ID,
        DIRECTION_NAME,
        STOP_ID,
        STOP_NAME,
        SUM(RIDES) as total_rides,
        SUM(REVENUE) as total_revenue,
        COUNT(DISTINCT VEHICLE_ID) as vehicles_operated,
        COUNT(DISTINCT DRIVER_ID) as drivers_scheduled,
        AVG(DELAY_MINUTES) as avg_delay_minutes,
        MAX(DELAY_MINUTES) as max_delay_minutes,
        MIN(DELAY_MINUTES) as min_delay_minutes,
        CURRENT_TIMESTAMP() as last_refresh_time
    FROM CALITP_PROD.MART_PAYMENTS.FCT_RIDES
    WHERE SERVICE_DATE >= CURRENT_DATE() - INTERVAL '30 days'
    GROUP BY
        SERVICE_DATE,
        OPERATOR_ID,
        OPERATOR_NAME,
        ROUTE_ID,
        ROUTE_NAME,
        DIRECTION_ID,
        DIRECTION_NAME,
        STOP_ID,
        STOP_NAME;

-- ============================================================================
-- Dynamic Table: Realtime Feed Summary
-- ============================================================================
CREATE OR REPLACE DYNAMIC TABLE FCT_RT_FEED_SUMMARY
    TARGET_LAG = '5 minutes'
    WAREHOUSE = ANALYTICS_WH
    COMMENT = 'Realtime feed quality summary dynamic table
              Monitors GTFS realtime feed health and performance.
              Updated continuously with 5 minute maximum latency.
              Tracks vehicle positions, trip updates, and alerts.
              Used for operational monitoring and SLA tracking.
              Source: MART_GTFS_RT.FCT_FEED_METRICS'
    AS
    SELECT
        FEED_ID,
        FEED_KEY,
        FEED_TIMESTAMP,
        MESSAGE_TYPE,
        ENTITY_COUNT,
        VALID_RECORDS,
        INVALID_RECORDS,
        PROCESSING_TIME_MS,
        LATENCY_SECONDS,
        FEED_HEALTH_SCORE,
        CASE
            WHEN FEED_HEALTH_SCORE >= 0.95 THEN 'EXCELLENT'
            WHEN FEED_HEALTH_SCORE >= 0.90 THEN 'GOOD'
            WHEN FEED_HEALTH_SCORE >= 0.85 THEN 'FAIR'
            WHEN FEED_HEALTH_SCORE >= 0.80 THEN 'POOR'
            ELSE 'CRITICAL'
        END as feed_status,
        LAST_UPDATE_TIME,
        CURRENT_TIMESTAMP() as summary_timestamp
    FROM CALITP_PROD.MART_GTFS_RT.FCT_FEED_METRICS
    WHERE FEED_TIMESTAMP >= CURRENT_TIMESTAMP() - INTERVAL '24 hours';

-- ============================================================================
-- Dynamic Table: Hourly Vehicle Position Statistics
-- ============================================================================
CREATE OR REPLACE DYNAMIC TABLE FCT_VEHICLE_POSITIONS_HOURLY
    TARGET_LAG = '15 minutes'
    WAREHOUSE = ANALYTICS_WH
    COMMENT = 'Hourly vehicle position statistics dynamic table
              Aggregates vehicle position data on hourly intervals.
              Updated continuously with 15 minute maximum latency.
              Calculates speed, coverage, and utilization metrics.
              Supports fleet management and operational analysis.
              Source: MART_GTFS_RT.FCT_VEHICLE_POSITIONS'
    AS
    SELECT
        DATE_TRUNC('HOUR', POSITION_TIMESTAMP) as position_hour,
        FEED_ID,
        FEED_KEY,
        ROUTE_ID,
        DIRECTION_ID,
        COUNT(*) as position_records,
        COUNT(DISTINCT VEHICLE_ID) as active_vehicles,
        AVG(SPEED) as avg_speed_mph,
        MAX(SPEED) as max_speed_mph,
        PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY SPEED) as median_speed_mph,
        AVG(BEARING) as avg_bearing,
        COUNT(CASE WHEN OCCUPANCY_STATUS = 'FULL' THEN 1 END) as full_vehicles,
        COUNT(CASE WHEN OCCUPANCY_STATUS = 'EMPTY' THEN 1 END) as empty_vehicles,
        COUNT(CASE WHEN OCCUPANCY_STATUS = 'MANY_SEATS_AVAILABLE' THEN 1 END) as seats_available_vehicles,
        COUNT(CASE WHEN STOP_SEQUENCE IS NOT NULL THEN 1 END) as at_stop_events,
        COUNT(DISTINCT STOP_ID) as unique_stops_served,
        STDDEV(SPEED) as speed_variance,
        CURRENT_TIMESTAMP() as calculation_time
    FROM CALITP_PROD.MART_GTFS_RT.FCT_VEHICLE_POSITIONS
    WHERE POSITION_TIMESTAMP >= CURRENT_TIMESTAMP() - INTERVAL '7 days'
    GROUP BY
        DATE_TRUNC('HOUR', POSITION_TIMESTAMP),
        FEED_ID,
        FEED_KEY,
        ROUTE_ID,
        DIRECTION_ID;

-- ============================================================================
-- Grant Dynamic Table Access
-- ============================================================================
GRANT SELECT ON DYNAMIC TABLE FCT_DAILY_RIDERSHIP TO ROLE ANALYST;
GRANT SELECT ON DYNAMIC TABLE FCT_DAILY_RIDERSHIP TO ROLE TABLEAU_SERVICE;

GRANT SELECT ON DYNAMIC TABLE FCT_RT_FEED_SUMMARY TO ROLE ANALYST;
GRANT SELECT ON DYNAMIC TABLE FCT_RT_FEED_SUMMARY TO ROLE TABLEAU_SERVICE;

GRANT SELECT ON DYNAMIC TABLE FCT_VEHICLE_POSITIONS_HOURLY TO ROLE ANALYST;
GRANT SELECT ON DYNAMIC TABLE FCT_VEHICLE_POSITIONS_HOURLY TO ROLE TABLEAU_SERVICE;

-- ============================================================================
-- Summary
-- ============================================================================
-- Created 3 dynamic tables in CALITP_PROD.ANALYTICS:
--
-- 1. FCT_DAILY_RIDERSHIP
--    Target Lag: 10 minutes
--    Warehouse: ANALYTICS_WH
--    Aggregates daily ridership by operator, route, direction, stop
--    Tracks rides, revenue, vehicles, drivers, and delays
--
-- 2. FCT_RT_FEED_SUMMARY
--    Target Lag: 5 minutes
--    Warehouse: ANALYTICS_WH
--    Monitors GTFS realtime feed health and performance
--    Tracks validity, latency, and health scores
--
-- 3. FCT_VEHICLE_POSITIONS_HOURLY
--    Target Lag: 15 minutes
--    Warehouse: ANALYTICS_WH
--    Hourly aggregation of vehicle position statistics
--    Tracks speed, occupancy, coverage, and utilization
--
-- Dynamic Table Features:
--   - Automatic incremental refresh
--   - Maintains freshness SLA via TARGET_LAG
--   - Can depend on other dynamic tables
--   - Visible in INFORMATION_SCHEMA.DYNAMIC_TABLES
--
-- Refresh Monitoring:
--   View refresh history: SELECT * FROM TABLE(INFORMATION_SCHEMA.DYNAMIC_TABLE_REFRESH_HISTORY(
--     'FCT_DAILY_RIDERSHIP'));
--
--   Check refresh lag: SELECT AVERAGE_LAG_MINUTES FROM SNOWFLAKE.ACCOUNT_USAGE.DYNAMIC_TABLES
--   WHERE TABLE_NAME = 'FCT_DAILY_RIDERSHIP';
--
-- Performance Optimization:
--   - Dynamic tables run in dedicated warehouse (ANALYTICS_WH)
--   - Uses multi-cluster scaling for concurrent refresh
--   - Automatic query optimization for incremental processing
--   - Fallback to full refresh if incremental fails
--
-- Cost Implications:
--   - Running costs for refresh operations
--   - Storage costs for materialized results
--   - Credit usage: ~2-5 credits per refresh (depending on data volume)
--
-- Next steps: Run 12_alerts/create_alerts.sql
