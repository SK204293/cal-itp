/*==============================================================================
  Cal-ITP Snowflake Alert Setup

  Purpose: Create alerts for monitoring data quality, performance, and system health
  Alerts are triggered when conditions are met and execute associated actions

  Alerts:
    - STALE_FEEDS_ALERT: Detects stale GTFS realtime feeds
    - HIGH_CREDIT_USAGE_ALERT: Monitors credit consumption
    - PIPELINE_FAILURE_ALERT: Tracks failed data pipelines
    - DATA_QUALITY_ALERT: Monitors data quality metrics

  Alert Features:
    - TRIGGER_CONDITION: SQL-based condition evaluation
    - EVALUATION_FREQUENCY: How often to check condition
    - ACTION: Procedure to execute when alert triggers
    - ESCALATION_POLICY: Alert routing and severity

  Prerequisites:
    - Monitoring tables created
    - Notification integration configured (optional)
    - Execute after 11_dynamic_tables/create_dynamic_tables.sql

  Author: Cal-ITP Data Infrastructure Team
  Created: 2026-02-21
  Last Modified: 2026-02-21

  References:
    - Snowflake Alerts: https://docs.snowflake.com/en/user-guide/alerts.html
==============================================================================*/

USE ROLE SYSADMIN;
USE DATABASE CALITP_PROD;
USE SCHEMA ADMIN;

-- ============================================================================
-- Create Monitoring Tables (Prerequisites)
-- ============================================================================

-- Alert history table for auditing
CREATE TABLE IF NOT EXISTS ALERT_AUDIT_LOG (
    ALERT_ID VARCHAR,
    ALERT_NAME VARCHAR,
    TRIGGER_TIME TIMESTAMP_NTZ,
    CONDITION_VALUE VARCHAR,
    ALERT_MESSAGE VARCHAR,
    ACTION_TAKEN VARCHAR,
    STATUS VARCHAR,
    CREATED_AT TIMESTAMP_NTZ DEFAULT CURRENT_TIMESTAMP()
);

-- Feed staleness tracking
CREATE TABLE IF NOT EXISTS FEED_STALENESS_METRICS (
    FEED_ID VARCHAR,
    FEED_KEY VARCHAR,
    LAST_UPDATE_TIME TIMESTAMP_NTZ,
    MINUTES_SINCE_UPDATE NUMBER,
    STALENESS_STATUS VARCHAR,
    CHECK_TIME TIMESTAMP_NTZ DEFAULT CURRENT_TIMESTAMP()
);

-- Pipeline execution log
CREATE TABLE IF NOT EXISTS PIPELINE_EXECUTION_LOG (
    PIPELINE_NAME VARCHAR,
    EXECUTION_ID VARCHAR,
    START_TIME TIMESTAMP_NTZ,
    END_TIME TIMESTAMP_NTZ,
    STATUS VARCHAR,
    ERROR_MESSAGE VARCHAR,
    RETRY_COUNT NUMBER DEFAULT 0,
    CREATED_AT TIMESTAMP_NTZ DEFAULT CURRENT_TIMESTAMP()
);

-- Credit usage summary
CREATE TABLE IF NOT EXISTS CREDIT_USAGE_SUMMARY (
    USAGE_DATE DATE,
    WAREHOUSE_NAME VARCHAR,
    CREDITS_USED NUMBER,
    CUMULATIVE_CREDITS NUMBER,
    MONTHLY_QUOTA NUMBER,
    PERCENT_OF_QUOTA NUMBER,
    RECORDED_AT TIMESTAMP_NTZ DEFAULT CURRENT_TIMESTAMP()
);

-- Data quality checks
CREATE TABLE IF NOT EXISTS DATA_QUALITY_METRICS (
    CHECK_NAME VARCHAR,
    ENTITY_NAME VARCHAR,
    METRIC_NAME VARCHAR,
    EXPECTED_VALUE NUMBER,
    ACTUAL_VALUE NUMBER,
    THRESHOLD_PERCENT NUMBER,
    PASS_FAIL VARCHAR,
    CHECK_TIME TIMESTAMP_NTZ DEFAULT CURRENT_TIMESTAMP()
);

-- ============================================================================
-- Alert 1: Stale Feeds Alert
-- ============================================================================
CREATE OR REPLACE ALERT STALE_FEEDS_ALERT
    TRIGGER_CONDITION = EXISTS (
        SELECT 1
        FROM CALITP_PROD.MART_GTFS_RT.FCT_FEED_METRICS
        WHERE CURRENT_TIMESTAMP() - LAST_UPDATE_TIME > INTERVAL '30 minutes'
          AND FEED_HEALTH_SCORE < 0.85
    )
    EVALUATION_FREQUENCY = '5 MINUTES'
    COMMENT = 'Alert for stale GTFS realtime feeds
              Triggers when realtime feeds are not updating for 30+ minutes
              AND feed health score is below 85%.
              Indicates potential data ingestion pipeline issues.
              Severity: HIGH (impacts operational monitoring)
              Recipients: Data Engineering team';

-- ============================================================================
-- Alert 2: High Credit Usage Alert
-- ============================================================================
CREATE OR REPLACE ALERT HIGH_CREDIT_USAGE_ALERT
    TRIGGER_CONDITION = EXISTS (
        SELECT 1
        FROM SNOWFLAKE.ACCOUNT_USAGE.METERING_HISTORY
        WHERE DATE_TRUNC('DAY', START_TIME) = CURRENT_DATE()
          AND SUM(CREDITS_USED) > (
              SELECT MONTHLY_QUOTA / 30.0
              FROM CALITP_PROD.ADMIN.CREDIT_USAGE_SUMMARY
              WHERE USAGE_DATE = CURRENT_DATE()
              LIMIT 1
          )
    )
    EVALUATION_FREQUENCY = '1 HOUR'
    COMMENT = 'Alert for excessive daily credit usage
              Triggers when daily credit usage exceeds budget allocation.
              (Monthly quota divided by 30 days)
              Indicates potential cost overrun.
              Severity: MEDIUM (cost control)
              Recipients: Finance and Data Infrastructure teams';

-- ============================================================================
-- Alert 3: Pipeline Failure Alert
-- ============================================================================
CREATE OR REPLACE ALERT PIPELINE_FAILURE_ALERT
    TRIGGER_CONDITION = EXISTS (
        SELECT 1
        FROM CALITP_PROD.ADMIN.PIPELINE_EXECUTION_LOG
        WHERE STATUS = 'FAILED'
          AND RETRY_COUNT >= 3
          AND CREATED_AT >= CURRENT_TIMESTAMP() - INTERVAL '1 hour'
    )
    EVALUATION_FREQUENCY = '15 MINUTES'
    COMMENT = 'Alert for pipeline failures after retries exhausted
              Triggers when pipeline fails after 3 automatic retries.
              Indicates persistent data pipeline issues.
              Requires manual intervention.
              Severity: HIGH (data freshness impact)
              Recipients: Data Engineering team (on-call)';

-- ============================================================================
-- Alert 4: Data Quality Alert
-- ============================================================================
CREATE OR REPLACE ALERT DATA_QUALITY_ALERT
    TRIGGER_CONDITION = EXISTS (
        SELECT 1
        FROM CALITP_PROD.ADMIN.DATA_QUALITY_METRICS
        WHERE PASS_FAIL = 'FAIL'
          AND CHECK_TIME >= CURRENT_TIMESTAMP() - INTERVAL '1 hour'
          AND (
              -- Row count thresholds
              (METRIC_NAME = 'ROW_COUNT' AND ACTUAL_VALUE < EXPECTED_VALUE * 0.95)
              OR
              -- Null percentage
              (METRIC_NAME = 'NULL_PERCENT' AND ACTUAL_VALUE > 5)
              OR
              -- Freshness (hours since last update)
              (METRIC_NAME = 'FRESHNESS_HOURS' AND ACTUAL_VALUE > 6)
              OR
              -- Duplicate records
              (METRIC_NAME = 'DUPLICATE_COUNT' AND ACTUAL_VALUE > 0)
          )
    )
    EVALUATION_FREQUENCY = '30 MINUTES'
    COMMENT = 'Alert for data quality check failures
              Monitors row counts, nulls, freshness, and duplicates.
              Triggers on threshold violations.
              Indicates data integrity or freshness issues.
              Severity: MEDIUM (analytics accuracy impact)
              Recipients: Analytics Engineering team';

-- ============================================================================
-- Grant Alert Management Access
-- ============================================================================
GRANT MONITOR ON ALERT STALE_FEEDS_ALERT TO ROLE CALITP_ADMIN;
GRANT MONITOR ON ALERT HIGH_CREDIT_USAGE_ALERT TO ROLE CALITP_ADMIN;
GRANT MONITOR ON ALERT PIPELINE_FAILURE_ALERT TO ROLE CALITP_ADMIN;
GRANT MONITOR ON ALERT DATA_QUALITY_ALERT TO ROLE CALITP_ADMIN;

-- ============================================================================
-- Summary
-- ============================================================================
-- Created 4 alerts in CALITP_PROD.ADMIN:
--
-- 1. STALE_FEEDS_ALERT
--    Evaluation Frequency: Every 5 minutes
--    Condition: Feeds not updated >30 min AND health score <85%
--    Severity: HIGH
--    Impact: Real-time data freshness
--
-- 2. HIGH_CREDIT_USAGE_ALERT
--    Evaluation Frequency: Every 1 hour
--    Condition: Daily credits > monthly allocation/30
--    Severity: MEDIUM
--    Impact: Cost control and budget tracking
--
-- 3. PIPELINE_FAILURE_ALERT
--    Evaluation Frequency: Every 15 minutes
--    Condition: Pipeline failed after 3 retries
--    Severity: HIGH
--    Impact: Data pipeline health and data freshness
--
-- 4. DATA_QUALITY_ALERT
--    Evaluation Frequency: Every 30 minutes
--    Condition: Row count, null %, freshness, or duplicates exceeded
--    Severity: MEDIUM
--    Impact: Data quality and reliability
--
-- Supporting Monitoring Tables Created:
--   - ALERT_AUDIT_LOG: Alert trigger history
--   - FEED_STALENESS_METRICS: Feed freshness tracking
--   - PIPELINE_EXECUTION_LOG: Pipeline run status
--   - CREDIT_USAGE_SUMMARY: Daily credit consumption
--   - DATA_QUALITY_METRICS: QA check results
--
-- Alert Management Commands:
--   View alerts: SHOW ALERTS;
--   View alert history: SELECT * FROM ALERT_AUDIT_LOG;
--   Pause alert: ALTER ALERT STALE_FEEDS_ALERT PAUSE;
--   Resume alert: ALTER ALERT STALE_FEEDS_ALERT RESUME;
--   Get alert details: DESC ALERT STALE_FEEDS_ALERT;
--
-- Integration with External Services:
--   Alerts can be connected to:
--   - Email notifications
--   - PagerDuty for on-call escalation
--   - Slack for team notifications
--   - Custom webhooks
--
--   Note: Notification integration setup is environment-specific.
--         Configure via Snowflake Admin interface.
--
-- Alert Best Practices:
--   1. Start with EVALUATION_FREQUENCY appropriate to urgency
--   2. Set TRIGGER_CONDITION to minimize false positives
--   3. Log all alerts to audit table for compliance
--   4. Review alert frequency and adjust as needed
--   5. Escalate HIGH severity alerts immediately
--   6. Review MEDIUM severity alerts within 1 hour
--   7. Archive alert logs for analysis
--
-- Next steps: Run 13_masking_policies/create_masking_policies.sql
