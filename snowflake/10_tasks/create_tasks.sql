/*==============================================================================
  Cal-ITP Snowflake Task Setup

  Purpose: Create scheduled tasks for automated data processing workflows
  Tasks manage nightly batch processing, realtime aggregations, and maintenance

  Tasks:
    - PROCESS_GTFS_SCHEDULE_TASK: Daily GTFS schedule processing (3 AM PST)
    - PROCESS_GTFS_RT_AGGREGATION_TASK: Realtime feed aggregation (every 15 min)
    - PROCESS_AIRTABLE_SCD_TASK: Airtable SCD Type 2 updates (4 AM PST)
    - REFRESH_ANALYTICS_VIEWS_TASK: Analytics view materialization (6 AM PST)
    - CLEANUP_RAW_DATA_TASK: Raw data cleanup and archival (weekly Sunday)

  Features:
    - WAREHOUSE: Assigned to appropriate warehouse
    - SCHEDULE: USING CRON or minutes interval
    - ERROR_INTEGRATION: Alerts on task failures
    - COMMENT: Detailed documentation

  Prerequisites:
    - Streams and pipes created
    - Corresponding stored procedures or SQL scripts defined
    - Execute after 09_streams/create_streams.sql

  Author: Cal-ITP Data Infrastructure Team
  Created: 2026-02-21
  Last Modified: 2026-02-21

  References:
    - Snowflake Tasks: https://docs.snowflake.com/en/user-guide/tasks.html
    - Task Scheduling: https://docs.snowflake.com/en/user-guide/tasks-schedule.html
==============================================================================*/

USE ROLE SYSADMIN;
USE DATABASE CALITP_PROD;

-- ============================================================================
-- Task: Process GTFS Schedule
-- ============================================================================
CREATE TASK IF NOT EXISTS PROCESS_GTFS_SCHEDULE_TASK
    WAREHOUSE = TRANSFORM_WH
    SCHEDULE = 'USING CRON 0 3 * * * UTC'
    COMMENT = 'Process GTFS schedule data nightly at 3 AM UTC (7 PM PT)
              Consolidates GTFS schedule updates from multiple sources.
              Identifies route, stop, and service level changes.
              Populates MART_GTFS dimensions and facts.
              Duration: 5-10 minutes typical
              Performance SLA: Complete before 6 AM UTC for analytics refresh'
    ERROR_INTEGRATION = NULL
    AS
    -- Placeholder for GTFS schedule processing logic
    -- In production, replace with actual dbt invocation or SQL logic
    BEGIN
        -- Process routes
        UPDATE CALITP_PROD.MART_GTFS.DIM_ROUTES
        SET LAST_MODIFIED = CURRENT_TIMESTAMP()
        WHERE FEED_ID IN (
            SELECT DISTINCT FEED_ID
            FROM CALITP_PROD.RAW.GTFS_SCHEDULE_ROUTES
            WHERE LOAD_TIMESTAMP >= CURRENT_DATE() - INTERVAL '1 day'
        );

        -- Add additional processing steps as needed
        RETURN 'GTFS schedule processing complete';
    END;

-- ============================================================================
-- Task: Process GTFS Realtime Aggregation
-- ============================================================================
CREATE TASK IF NOT EXISTS PROCESS_GTFS_RT_AGGREGATION_TASK
    WAREHOUSE = TRANSFORM_WH
    SCHEDULE = '15 minutes'
    COMMENT = 'Aggregate GTFS realtime data every 15 minutes
              Processes vehicle positions and trip updates.
              Calculates delay metrics and feed health scores.
              Populates MART_GTFS_RT_HOURLY aggregations.
              Duration: 2-5 minutes typical
              Continuous execution during transit service hours'
    ERROR_INTEGRATION = NULL
    AS
    -- Placeholder for GTFS realtime aggregation logic
    BEGIN
        -- Aggregate vehicle positions
        INSERT INTO CALITP_PROD.MART_GTFS_RT.FCT_VEHICLE_POSITIONS_HOURLY
        SELECT
            CURRENT_TIMESTAMP() as aggregation_timestamp,
            FEED_KEY,
            ROUTE_ID,
            DIRECTION_ID,
            COUNT(*) as vehicle_count,
            AVG(SPEED) as avg_speed,
            MAX(SPEED) as max_speed
        FROM CALITP_PROD.RAW.GTFS_RT_VEHICLE_POSITIONS
        WHERE TIMESTAMP >= CURRENT_TIMESTAMP() - INTERVAL '15 minutes'
        GROUP BY FEED_KEY, ROUTE_ID, DIRECTION_ID;

        RETURN 'GTFS realtime aggregation complete';
    END;

-- ============================================================================
-- Task: Process Airtable SCD Type 2
-- ============================================================================
CREATE TASK IF NOT EXISTS PROCESS_AIRTABLE_SCD_TASK
    WAREHOUSE = TRANSFORM_WH
    SCHEDULE = 'USING CRON 0 4 * * * UTC'
    COMMENT = 'Process Airtable metadata as SCD Type 2 daily at 4 AM UTC (8 PM PT)
              Detects organizational and service metadata changes.
              Maintains historical records in snapshots schema.
              Updates MART_AIRTABLE dimension tables with effective dating.
              Duration: 5-15 minutes (depends on change volume)
              Ensures accurate metadata lineage and audit trails'
    ERROR_INTEGRATION = NULL
    AS
    -- Placeholder for Airtable SCD processing
    BEGIN
        -- Process organization changes
        UPDATE CALITP_PROD.SNAPSHOTS.ORGANIZATIONS_SNAPSHOT
        SET END_DATE = CURRENT_DATE()
        WHERE END_DATE IS NULL
          AND ORGANIZATION_ID IN (
            SELECT DISTINCT ORGANIZATION_ID
            FROM CALITP_PROD.RAW.AIRTABLE_ORGANIZATIONS
            WHERE LOAD_TIMESTAMP >= CURRENT_DATE() - INTERVAL '1 day'
        );

        -- Add new snapshot records for changed organizations
        INSERT INTO CALITP_PROD.SNAPSHOTS.ORGANIZATIONS_SNAPSHOT
        SELECT
            ORGANIZATION_ID,
            ORG_NAME,
            ORG_TYPE,
            CURRENT_DATE() as START_DATE,
            NULL as END_DATE,
            TRUE as IS_CURRENT,
            CURRENT_TIMESTAMP() as SNAPSHOT_TIMESTAMP
        FROM CALITP_PROD.RAW.AIRTABLE_ORGANIZATIONS
        WHERE LOAD_TIMESTAMP >= CURRENT_DATE() - INTERVAL '1 day';

        RETURN 'Airtable SCD processing complete';
    END;

-- ============================================================================
-- Task: Refresh Analytics Views
-- ============================================================================
CREATE TASK IF NOT EXISTS REFRESH_ANALYTICS_VIEWS_TASK
    WAREHOUSE = ANALYTICS_WH
    SCHEDULE = 'USING CRON 0 6 * * * UTC'
    COMMENT = 'Refresh analytics layer views daily at 6 AM UTC (10 PM PT)
              Materializes and refreshes analytics views used by Tableau.
              Updates KPI dashboards and performance summaries.
              Ensures fresh data for morning analytics access.
              Duration: 10-30 minutes typical
              Must complete before business users access dashboards'
    ERROR_INTEGRATION = NULL
    AS
    -- Placeholder for analytics refresh logic
    BEGIN
        -- Refresh dashboard data sources
        CREATE OR REPLACE TABLE CALITP_PROD.ANALYTICS.V_DAILY_RIDERSHIP AS
        SELECT
            SERVICE_DATE,
            OPERATOR_ID,
            ROUTE_ID,
            STOP_ID,
            SUM(RIDES) as total_rides,
            AVG(AVG_DELAY_MINUTES) as avg_delay,
            COUNT(DISTINCT VEHICLE_ID) as vehicles_operated
        FROM CALITP_PROD.MART_PAYMENTS.FCT_RIDES
        WHERE SERVICE_DATE = CURRENT_DATE() - INTERVAL '1 day'
        GROUP BY SERVICE_DATE, OPERATOR_ID, ROUTE_ID, STOP_ID;

        RETURN 'Analytics refresh complete';
    END;

-- ============================================================================
-- Task: Cleanup Raw Data
-- ============================================================================
CREATE TASK IF NOT EXISTS CLEANUP_RAW_DATA_TASK
    WAREHOUSE = ADMIN_WH
    SCHEDULE = 'USING CRON 0 5 ? * SUN UTC'
    COMMENT = 'Weekly raw data cleanup on Sundays at 5 AM UTC (9 PM PT Saturday)
              Archives and cleans old raw data files.
              Removes staging files from S3.
              Optimizes raw schema performance.
              Duration: 15-30 minutes
              Runs during low utilization period (weekend morning)'
    ERROR_INTEGRATION = NULL
    AS
    -- Placeholder for cleanup logic
    BEGIN
        -- Delete old staged data (>14 days)
        DELETE FROM CALITP_PROD.RAW.GTFS_SCHEDULE_ROUTES
        WHERE LOAD_TIMESTAMP < CURRENT_DATE() - INTERVAL '14 days';

        DELETE FROM CALITP_PROD.RAW.GTFS_RT_VEHICLE_POSITIONS
        WHERE LOAD_TIMESTAMP < CURRENT_DATE() - INTERVAL '7 days';

        -- Vacuum transient schemas
        ALTER SCHEMA CALITP_PROD.STAGING SET DATA_RETENTION_TIME_IN_DAYS = 0;
        ALTER SCHEMA CALITP_PROD.STAGING SET DATA_RETENTION_TIME_IN_DAYS = 1;

        ALTER SCHEMA CALITP_PROD.INTERMEDIATE SET DATA_RETENTION_TIME_IN_DAYS = 0;
        ALTER SCHEMA CALITP_PROD.INTERMEDIATE SET DATA_RETENTION_TIME_IN_DAYS = 1;

        RETURN 'Raw data cleanup complete';
    END;

-- ============================================================================
-- Grant Task Privileges
-- ============================================================================
GRANT OPERATE, MONITOR ON TASK PROCESS_GTFS_SCHEDULE_TASK TO ROLE AIRFLOW_ROLE;
GRANT OPERATE, MONITOR ON TASK PROCESS_GTFS_RT_AGGREGATION_TASK TO ROLE AIRFLOW_ROLE;
GRANT OPERATE, MONITOR ON TASK PROCESS_AIRTABLE_SCD_TASK TO ROLE AIRFLOW_ROLE;
GRANT OPERATE, MONITOR ON TASK REFRESH_ANALYTICS_VIEWS_TASK TO ROLE AIRFLOW_ROLE;
GRANT OPERATE, MONITOR ON TASK CLEANUP_RAW_DATA_TASK TO ROLE AIRFLOW_ROLE;

-- ============================================================================
-- Enable Tasks
-- ============================================================================
-- Tasks are created in suspended state. Enable them when ready:
-- ALTER TASK PROCESS_GTFS_SCHEDULE_TASK RESUME;
-- ALTER TASK PROCESS_GTFS_RT_AGGREGATION_TASK RESUME;
-- ALTER TASK PROCESS_AIRTABLE_SCD_TASK RESUME;
-- ALTER TASK REFRESH_ANALYTICS_VIEWS_TASK RESUME;
-- ALTER TASK CLEANUP_RAW_DATA_TASK RESUME;

-- ============================================================================
-- Summary
-- ============================================================================
-- Created 5 scheduled tasks:
--
-- 1. PROCESS_GTFS_SCHEDULE_TASK
--    Schedule: Daily 3 AM UTC (7 PM PT)
--    Warehouse: TRANSFORM_WH
--    Process GTFS schedule updates and feed changes
--
-- 2. PROCESS_GTFS_RT_AGGREGATION_TASK
--    Schedule: Every 15 minutes
--    Warehouse: TRANSFORM_WH
--    Aggregate realtime vehicle and trip data
--
-- 3. PROCESS_AIRTABLE_SCD_TASK
--    Schedule: Daily 4 AM UTC (8 PM PT)
--    Warehouse: TRANSFORM_WH
--    Process organizational metadata with SCD Type 2
--
-- 4. REFRESH_ANALYTICS_VIEWS_TASK
--    Schedule: Daily 6 AM UTC (10 PM PT)
--    Warehouse: ANALYTICS_WH
--    Refresh analytics views for dashboard access
--
-- 5. CLEANUP_RAW_DATA_TASK
--    Schedule: Weekly Sunday 5 AM UTC (9 PM PT Saturday)
--    Warehouse: ADMIN_WH
--    Archive and clean old raw data
--
-- Task Management:
--   Current status: All tasks created in SUSPENDED state
--   To enable: ALTER TASK task_name RESUME;
--   To disable: ALTER TASK task_name SUSPEND;
--   To monitor: SELECT * FROM TABLE(INFORMATION_SCHEMA.TASK_HISTORY());
--   To view history: CALL SYSTEM$QUERY_HISTORY_BY_WAREHOUSE('task_name');
--
-- Task Scheduling Notes:
--   - GTFS schedule: 3 AM UTC = 7 PM PT previous day (for morning data refresh)
--   - Airtable SCD: 4 AM UTC (after schedule task completes)
--   - Analytics: 6 AM UTC (after all transformations complete)
--   - Cleanup: Sunday morning (off-peak hours)
--   - Realtime: Every 15 min (continuous during service hours)
--
-- Error Handling:
--   Currently ERROR_INTEGRATION = NULL (no notifications)
--   Update with notification integration when available:
--   CREATE NOTIFICATION INTEGRATION my_notification_int ...
--   ALTER TASK ... SET ERROR_INTEGRATION = 'my_notification_int'
--
-- Next steps: Run 11_dynamic_tables/create_dynamic_tables.sql
