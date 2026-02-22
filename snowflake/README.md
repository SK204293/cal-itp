# Cal-ITP Snowflake DDL Scripts

Comprehensive production-ready SQL scripts for the Cal-ITP Transit Data Platform on Snowflake.

## Overview

This directory contains 14 modular DDL scripts that establish the complete Snowflake infrastructure for Cal-ITP's transit data platform. Scripts are organized by functional area and should be executed in order.

**Total Lines of Code:** 3,125 lines
**Total Files:** 13 SQL scripts + 1 bash runner
**Execution Time:** ~30-45 minutes (depends on network and Snowflake performance)

## Directory Structure

```
snowflake/
├── 01_databases/
│   └── create_databases.sql              (67 lines)
├── 02_schemas/
│   └── create_schemas.sql                (277 lines)
├── 03_warehouses/
│   └── create_warehouses.sql             (155 lines)
├── 04_roles/
│   └── create_roles.sql                  (482 lines)
├── 05_storage_integration/
│   └── create_storage_integration.sql    (136 lines)
├── 06_file_formats/
│   └── create_file_formats.sql           (103 lines)
├── 07_stages/
│   └── create_stages.sql                 (192 lines)
├── 08_pipes/
│   └── create_pipes.sql                  (270 lines)
├── 09_streams/
│   └── create_streams.sql                (168 lines)
├── 10_tasks/
│   └── create_tasks.sql                  (277 lines)
├── 11_dynamic_tables/
│   └── create_dynamic_tables.sql         (213 lines)
├── 12_alerts/
│   └── create_alerts.sql                 (258 lines)
├── 13_masking_policies/
│   └── create_masking_policies.sql       (246 lines)
├── run_all.sh                            (281 lines)
└── README.md                             (this file)
```

## Script Descriptions

### 1. Databases (01_databases/create_databases.sql)

Creates three primary databases with appropriate data retention policies:

- **CALITP_PROD**: Production database (14-day retention)
- **CALITP_DEV**: Development database (1-day retention)
- **CALITP_STAGING**: Staging/QA database (7-day retention)

**Ownership:** ACCOUNTADMIN role with SYSADMIN usage grants

### 2. Schemas (02_schemas/create_schemas.sql)

Creates 13 schemas in each database for organized data management:

**Data Layers:**
- **RAW**: Snowpipe ingestion layer (persistent)
- **STAGING**: dbt staging views (transient, 1-day retention)
- **INTERMEDIATE**: dbt intermediate transforms (transient, 1-day retention)

**Data Marts:**
- **MART_GTFS**: GTFS schedule facts and dimensions
- **MART_GTFS_RT**: GTFS realtime facts and dimensions
- **MART_PAYMENTS**: Payment and Littlepay data
- **MART_AIRTABLE**: Airtable metadata and master data
- **MART_TRANSIT_DATABASE**: NTD and transit database
- **MART_ELAVON**: Elavon payment processor data
- **MART_BENEFITS**: Benefits and eligibility data
- **MART_SHARED**: Conformed dimensions across marts

**Consumption Layers:**
- **ANALYTICS**: Tableau BI semantic layer
- **SNAPSHOTS**: dbt SCD Type 2 slowly changing dimensions
- **ADMIN**: Administrative and monitoring tables

### 3. Warehouses (03_warehouses/create_warehouses.sql)

Creates 5 compute warehouses optimized for different workloads:

| Warehouse | Size | Clusters | Use Case |
|-----------|------|----------|----------|
| LOADING_WH | SMALL | 1 | Snowpipe ingestion |
| TRANSFORM_WH | MEDIUM | 1-3 | dbt production transforms |
| TRANSFORM_DEV_WH | XSMALL | 1 | dbt development |
| ANALYTICS_WH | MEDIUM | 1-4 (ECONOMY) | Tableau and BI queries |
| ADMIN_WH | XSMALL | 1 | Admin and monitoring |

**Cost Optimization:** Auto-suspend timers, transient schemas, economy scaling

### 4. Roles (04_roles/create_roles.sql)

Implements comprehensive RBAC hierarchy with 8 roles:

| Role | Purpose | Permissions |
|------|---------|-------------|
| CALITP_ADMIN | Full platform access | All objects, can manage roles |
| DATA_ENGINEER | Pipeline management | Read/write raw, manage pipes |
| ANALYTICS_ENGINEER | Data modeling | Read raw, write marts/analytics |
| ANALYST | Analytics access | Read-only marts and analytics |
| TABLEAU_SERVICE | BI platform | Read analytics views |
| DBT_PROD_ROLE | dbt production | dbt cloud service account |
| DBT_DEV_ROLE | dbt development | Limited to DEV/STAGING |
| AIRFLOW_ROLE | Orchestration | Snowpipe and task management |

**Authorization Model:** Principle of least privilege, role separation

### 5. Storage Integration (05_storage_integration/create_storage_integration.sql)

Configures S3 storage integration for:
- Snowpipe continuous ingestion
- External stage definitions
- S3 bucket access via IAM role

**S3 Locations:**
- `s3://calitp-data-staged/` - All data
- `s3://calitp-data-staged/gtfs_schedule/` - Schedule data
- `s3://calitp-data-staged/gtfs_rt/` - Realtime data
- `s3://calitp-data-staged/airtable/` - Metadata
- `s3://calitp-data-staged/payments/` - Payment data
- `s3://calitp-data-staged/transit_database/` - NTD data
- `s3://calitp-data-staged/elavon/` - Payment processor
- `s3://calitp-data-staged/benefits/` - Benefits data

**Prerequisites:** AWS IAM role with S3 access, trust policy setup

### 6. File Formats (06_file_formats/create_file_formats.sql)

Defines 3 file formats for data ingestion:

- **PARQUET_FORMAT**: Apache Parquet with Snappy compression
  - Used for: GTFS schedule, realtime, payments, transit data
  - Benefits: Efficient columnar storage, excellent compression

- **JSON_FORMAT**: JSON with outer array stripping
  - Used for: Airtable API responses
  - Benefits: Handles nested API structures

- **CSV_FORMAT**: Standard CSV with comma delimiter
  - Used for: Reference files and supplementary data
  - Features: Header skip, quoted field handling

### 7. Stages (07_stages/create_stages.sql)

Creates 9 external S3 stages for data ingestion:

- GTFS_SCHEDULE_STAGE
- GTFS_RT_VEHICLE_POSITIONS_STAGE
- GTFS_RT_TRIP_UPDATES_STAGE
- GTFS_RT_SERVICE_ALERTS_STAGE
- AIRTABLE_STAGE
- PAYMENTS_STAGE
- TRANSIT_DATABASE_STAGE
- ELAVON_STAGE
- BENEFITS_STAGE

**Stage Features:**
- External stage definition (no data copies)
- File format specification
- Location path with structure
- Accessible by DATA_ENGINEER and AIRFLOW_ROLE

### 8. Snowpipes (08_pipes/create_pipes.sql)

Configures 18 continuous data ingestion pipelines:

**GTFS Schedule (7 pipes):**
- Routes, Stops, Trips, Stop Times, Calendar, Shapes, Agency

**GTFS Realtime (3 pipes):**
- Vehicle Positions, Trip Updates, Service Alerts

**Airtable Metadata (4 pipes):**
- Organizations, GTFS Datasets, Services, Quality Issues

**Payments (3 pipes):**
- Rides, Authorizations, Settlements

**Pipe Configuration:**
- AUTO_INGEST=TRUE: Continuous triggered by S3 events
- MATCH_BY_COLUMN_NAME: Schema evolution support
- ON_ERROR=CONTINUE: Graceful error handling
- PARQUET/JSON format matching

**Prerequisites:**
- S3 bucket event notifications enabled
- IAM trust policy configured
- Raw tables created

### 9. Change Data Capture Streams (09_streams/create_streams.sql)

Creates 7 CDC streams for detecting table changes:

- GTFS_SCHEDULE_ROUTES_STREAM
- GTFS_RT_VEHICLE_POSITIONS_STREAM
- GTFS_RT_TRIP_UPDATES_STREAM
- PAYMENTS_RIDES_STREAM
- PAYMENTS_AUTHORIZATIONS_STREAM
- AIRTABLE_GTFS_DATASETS_STREAM
- AIRTABLE_ORGANIZATIONS_STREAM

**Stream Features:**
- APPEND_ONLY=FALSE: Captures INSERT/UPDATE/DELETE
- SHOW_INITIAL_ROWS=FALSE: No historical data
- Metadata columns: ACTION, ISUPDATE, ROW_ID
- 14-day retention (database retention period)

**Usage:**
- Downstream task processing
- Stored procedure triggers
- Incremental loads to marts

### 10. Scheduled Tasks (10_tasks/create_tasks.sql)

Creates 5 automated scheduled tasks:

| Task | Schedule | Warehouse | Purpose |
|------|----------|-----------|---------|
| PROCESS_GTFS_SCHEDULE_TASK | Daily 3 AM UTC | TRANSFORM_WH | Process GTFS schedule updates |
| PROCESS_GTFS_RT_AGGREGATION_TASK | Every 15 min | TRANSFORM_WH | Aggregate realtime data |
| PROCESS_AIRTABLE_SCD_TASK | Daily 4 AM UTC | TRANSFORM_WH | SCD Type 2 metadata tracking |
| REFRESH_ANALYTICS_VIEWS_TASK | Daily 6 AM UTC | ANALYTICS_WH | Refresh Tableau data sources |
| CLEANUP_RAW_DATA_TASK | Weekly Sunday 5 AM UTC | ADMIN_WH | Archive old raw data |

**Task Management:**
- Initial state: SUSPENDED (enable when ready)
- Enable: `ALTER TASK task_name RESUME;`
- Disable: `ALTER TASK task_name SUSPEND;`
- Monitor: `SELECT * FROM TABLE(INFORMATION_SCHEMA.TASK_HISTORY());`

### 11. Dynamic Tables (11_dynamic_tables/create_dynamic_tables.sql)

Creates 3 automatically maintained aggregations:

| Dynamic Table | Target Lag | Purpose |
|---|---|---|
| FCT_DAILY_RIDERSHIP | 10 minutes | Daily ridership by operator, route, stop |
| FCT_RT_FEED_SUMMARY | 5 minutes | Realtime feed health and performance |
| FCT_VEHICLE_POSITIONS_HOURLY | 15 minutes | Hourly vehicle statistics |

**Dynamic Table Benefits:**
- Automatic incremental refresh
- Configurable staleness SLA (TARGET_LAG)
- Dependency management
- Built-in error handling

**Usage:**
- Fast dashboards without materializing manually
- Real-time KPI aggregations
- Analytics layer optimization

### 12. Alerts (12_alerts/create_alerts.sql)

Creates 4 monitoring alerts with automated responses:

| Alert | Frequency | Condition | Severity |
|---|---|---|---|
| STALE_FEEDS_ALERT | Every 5 min | No feed update >30 min AND health <85% | HIGH |
| HIGH_CREDIT_USAGE_ALERT | Every 1 hour | Daily credits > monthly allocation/30 | MEDIUM |
| PIPELINE_FAILURE_ALERT | Every 15 min | Pipeline failed after 3 retries | HIGH |
| DATA_QUALITY_ALERT | Every 30 min | Row count, null %, freshness, or duplicate thresholds | MEDIUM |

**Supporting Tables:**
- ALERT_AUDIT_LOG: Alert trigger history
- FEED_STALENESS_METRICS: Feed freshness
- PIPELINE_EXECUTION_LOG: Job status
- CREDIT_USAGE_SUMMARY: Cost tracking
- DATA_QUALITY_METRICS: QA results

**Alert Features:**
- Role-based trigger conditions
- Audit logging for compliance
- Configurable evaluation frequency
- Extensible with notification integrations

### 13. Column-Level Masking (13_masking_policies/create_masking_policies.sql)

Implements 3 role-based masking policies for PII protection:

| Policy | Protects | Admin Access | Engineer Access | Analyst Access |
|---|---|---|---|---|
| PII_EMAIL_MASK | Email addresses | Unmasked | Unmasked | ***@***.*** |
| PII_PHONE_MASK | Phone numbers | Unmasked | Unmasked | ***-***-**** |
| PAYMENT_TOKEN_MASK | Payment tokens | Unmasked | First 6 + last 4 | **** |

**Applied to Tables:**
- MART_PAYMENTS.FCT_RIDES
- MART_PAYMENTS.FCT_AUTHORIZATIONS
- MART_PAYMENTS.FCT_SETTLEMENTS
- MART_BENEFITS.FCT_BENEFIT_ENROLLMENTS
- MART_BENEFITS.FCT_ELIGIBILITY
- MART_AIRTABLE.DIM_ORGANIZATIONS

**Security Features:**
- Role-based transparent masking
- PCI-DSS compliant payment masking
- Audit trail in QUERY_HISTORY
- Compatible with row-level security

### 14. Master Runner Script (run_all.sh)

Automated bash script to execute all DDL scripts in correct order.

**Usage:**
```bash
./run_all.sh <snowflake_account> <snowflake_user> [warehouse]

# Example
./run_all.sh xy12345.us-west-2 admin_user TRANSFORM_WH
```

**Features:**
- Pre-flight checks (snowsql, connection)
- Sequential script execution
- Comprehensive logging
- Error handling and recovery
- Color-coded output
- Summary report

**Output:**
- Log file: `logs/snowflake_ddl_YYYYMMDD_HHMMSS.log`
- Status updates during execution
- Summary of successes/failures

## Execution Guide

### Prerequisites

1. **Snowflake CLI (snowsql)** installed and in PATH
   ```bash
   # Install on macOS
   brew install snowflake-snowsql

   # Or download from: https://docs.snowflake.com/en/user-guide/snowsql.html
   ```

2. **Snowflake credentials configured** in `~/.snowsql/config`
   ```ini
   [calitp]
   accountname = xy12345.us-west-2
   username = admin_user
   password = your_password  # Or use AWS credentials
   ```

3. **AWS credentials** (for S3 access)
   - S3 bucket created: `s3://calitp-data-staged/`
   - IAM role created with S3 permissions
   - Trust policy configured for Snowflake

4. **Directory structure** verified
   - All SQL files in place
   - `run_all.sh` is executable
   - `logs/` directory will be created automatically

### Step-by-Step Execution

#### Option 1: Automated (Recommended)

```bash
cd /path/to/snowflake/

# Run all scripts
./run_all.sh xy12345.us-west-2 admin_user TRANSFORM_WH

# Review logs
tail -f logs/snowflake_ddl_*.log
```

#### Option 2: Manual Script-by-Script

```bash
# Execute each script in order
snowsql -a xy12345.us-west-2 -u admin_user -f 01_databases/create_databases.sql
snowsql -a xy12345.us-west-2 -u admin_user -f 02_schemas/create_schemas.sql
snowsql -a xy12345.us-west-2 -u admin_user -f 03_warehouses/create_warehouses.sql
# ... continue for each script
```

#### Option 3: Individual Script in Database

```bash
# For debugging specific scripts
snowsql -a xy12345.us-west-2 -u admin_user \
  -d CALITP_PROD \
  -f 04_roles/create_roles.sql
```

### Post-Execution Steps

1. **Verify database creation:**
   ```sql
   SHOW DATABASES;
   ```

2. **Configure AWS IAM role:**
   - Get integration details:
     ```sql
     DESC STORAGE INTEGRATION S3_CALITP_INTEGRATION;
     ```
   - Update AWS trust policy with STORAGE_AWS_IAM_USER_ARN and STORAGE_AWS_EXTERNAL_ID

3. **Enable S3 event notifications:**
   - Configure S3 bucket to send notifications to SNS
   - SNS topic will be created by Snowflake

4. **Enable suspended tasks:**
   ```sql
   ALTER TASK PROCESS_GTFS_SCHEDULE_TASK RESUME;
   ALTER TASK PROCESS_GTFS_RT_AGGREGATION_TASK RESUME;
   ALTER TASK PROCESS_AIRTABLE_SCD_TASK RESUME;
   ALTER TASK REFRESH_ANALYTICS_VIEWS_TASK RESUME;
   ALTER TASK CLEANUP_RAW_DATA_TASK RESUME;
   ```

5. **Test Snowpipe ingestion:**
   ```sql
   -- Check pipe status
   SHOW PIPES;

   -- Manual load for testing
   ALTER PIPE GTFS_SCHEDULE_ROUTES_PIPE REFRESH;

   -- Monitor progress
   SELECT * FROM TABLE(INFORMATION_SCHEMA.PIPE_USAGE_HISTORY());
   ```

6. **Create raw tables:**
   - Raw tables must exist before Snowpipe can load data
   - Reference dbt models or manual CREATE TABLE statements

7. **Monitor dynamic tables:**
   ```sql
   SELECT * FROM INFORMATION_SCHEMA.DYNAMIC_TABLES;
   SELECT * FROM TABLE(INFORMATION_SCHEMA.DYNAMIC_TABLE_REFRESH_HISTORY());
   ```

8. **Review masking policies:**
   ```sql
   SELECT * FROM INFORMATION_SCHEMA.MASKING_POLICIES;
   DESC MASKING POLICY PII_EMAIL_MASK;
   ```

## Configuration Notes

### Database Retention Policies

- **CALITP_PROD**: 14 days (supports 14-day time travel)
- **CALITP_DEV**: 1 day (cost optimization)
- **CALITP_STAGING**: 7 days (integration testing)

Transient schemas reduce retention overhead:
- STAGING: 1 day
- INTERMEDIATE: 1 day

### Warehouse Sizing

Size estimates based on typical usage:

| Warehouse | Typical Monthly Cost | Notes |
|-----------|---|---|
| LOADING_WH | $50-100 | Variable based on data volume |
| TRANSFORM_WH | $200-400 | Batch job cost |
| TRANSFORM_DEV_WH | $30-60 | Development usage |
| ANALYTICS_WH | $100-300 | Tableau user concurrency |
| ADMIN_WH | $20-40 | Maintenance tasks |

**Total Estimated:** $400-900/month (highly variable)

### Task Scheduling

Times optimized for PST timezone (business hours):

- 3 AM UTC = 7 PM PT previous day (overnight batch)
- 4 AM UTC = 8 PM PT previous day (after GTFS process)
- 5 AM UTC = 9 PM PT previous day (off-peak cleanup)
- 6 AM UTC = 10 PM PT previous day (analytics refresh before morning)

Adjust USING CRON schedules if different timezone is needed.

### S3 Bucket Structure

Expected S3 structure for Snowpipe:

```
s3://calitp-data-staged/
├── gtfs_schedule/
│   ├── routes/
│   ├── stops/
│   ├── trips/
│   ├── stop_times/
│   ├── calendar/
│   ├── shapes/
│   └── agency/
├── gtfs_rt/
│   ├── vehicle_positions/
│   ├── trip_updates/
│   └── service_alerts/
├── airtable/
│   ├── organizations/
│   ├── gtfs_datasets/
│   ├── services/
│   └── quality_issues/
├── payments/
│   ├── rides/
│   ├── authorizations/
│   └── settlements/
├── transit_database/
├── elavon/
└── benefits/
```

## Security Considerations

### Role-Based Access Control

- **CALITP_ADMIN**: Restricted to infrastructure leads (2-3 users)
- **DATA_ENGINEER**: Full pipeline access (5-10 users)
- **ANALYTICS_ENGINEER**: Model development (5-8 users)
- **ANALYST**: BI consumer access (20+ users)
- **Service Accounts**: dbt, Airflow, Tableau only

### Data Classification

- **Highly Sensitive**: Payment tokens, cards (masking required)
- **Sensitive**: PII (emails, phones - masking applied)
- **Internal**: Operational data (restricted to data team)
- **Public**: GTFS schedule, status feeds

### Audit & Compliance

- All queries logged in QUERY_HISTORY
- Masking policies track access by role
- Alert audit log maintains compliance trail
- 14-day retention supports investigations

## Troubleshooting

### Common Issues

**Connection Refused**
```bash
# Verify credentials
snowsql -a xy12345.us-west-2 -u admin_user --test
```

**Permission Denied**
```sql
-- Check role grants
SHOW GRANTS TO ROLE DATA_ENGINEER;
SHOW GRANTS ON DATABASE CALITP_PROD TO ROLE DATA_ENGINEER;
```

**Snowpipe Not Ingesting**
```sql
-- Check pipe status
SHOW PIPES;

-- Manual refresh
ALTER PIPE GTFS_SCHEDULE_ROUTES_PIPE REFRESH;

-- View execution history
SELECT * FROM TABLE(INFORMATION_SCHEMA.PIPE_USAGE_HISTORY());

-- Check for errors
SELECT * FROM INFORMATION_SCHEMA.COPY_HISTORY(
    database_name=>'CALITP_PROD',
    schema_name=>'RAW'
);
```

**High Credit Usage**
```sql
-- Analyze by warehouse
SELECT WAREHOUSE_NAME, SUM(CREDITS_USED)
FROM SNOWFLAKE.ACCOUNT_USAGE.METERING_HISTORY
WHERE DATE_TRUNC('DAY', START_TIME) = CURRENT_DATE()
GROUP BY WAREHOUSE_NAME
ORDER BY 2 DESC;

-- Check query performance
SELECT
    QUERY_ID,
    DATABASE_NAME,
    SCHEMA_NAME,
    QUERY_TEXT,
    EXECUTION_TIME,
    CREDITS_USED
FROM SNOWFLAKE.ACCOUNT_USAGE.QUERY_HISTORY
WHERE START_TIME >= CURRENT_TIMESTAMP() - INTERVAL '1 day'
ORDER BY CREDITS_USED DESC
LIMIT 20;
```

### Logs and Monitoring

**View execution logs:**
```bash
tail -f logs/snowflake_ddl_*.log
```

**Monitor task execution:**
```sql
SELECT * FROM TABLE(INFORMATION_SCHEMA.TASK_HISTORY());

-- Filter by task
SELECT * FROM TABLE(INFORMATION_SCHEMA.TASK_HISTORY(
    DATABASE_NAME => 'CALITP_PROD',
    SCHEMA_NAME => 'ADMIN',
    TASK_NAME => 'PROCESS_GTFS_SCHEDULE_TASK'
));
```

**Check dynamic table refresh:**
```sql
SELECT * FROM TABLE(INFORMATION_SCHEMA.DYNAMIC_TABLE_REFRESH_HISTORY(
    DATABASE_NAME => 'CALITP_PROD',
    SCHEMA_NAME => 'ANALYTICS',
    TABLE_NAME => 'FCT_DAILY_RIDERSHIP'
));
```

## Performance Tuning

### Query Optimization

1. **Use transient schemas** for temporary data (saves retention costs)
2. **Cluster keys** on high-cardinality columns (FEED_ID, ROUTE_ID)
3. **Materialized views** instead of computed columns
4. **Dynamic tables** for continuous aggregations

### Cost Optimization

1. **Right-size warehouses** based on actual workload
2. **Use ECONOMY mode** for bursty multi-user workloads
3. **Schedule batch jobs** during off-peak hours
4. **Archive old data** to S3 (use DELETE with 14-day buffer)
5. **Monitor credit usage** via alerts

## Maintenance

### Weekly Tasks

```sql
-- Check alert status
SHOW ALERTS;

-- Monitor pipe health
SELECT * FROM TABLE(INFORMATION_SCHEMA.PIPE_USAGE_HISTORY());

-- Review error logs
SELECT * FROM CALITP_PROD.ADMIN.ALERT_AUDIT_LOG
WHERE TRIGGER_TIME >= CURRENT_TIMESTAMP() - INTERVAL '7 days';
```

### Monthly Tasks

```sql
-- Review credit usage
SELECT * FROM CALITP_PROD.ADMIN.CREDIT_USAGE_SUMMARY
WHERE USAGE_DATE >= CURRENT_DATE() - INTERVAL '30 days';

-- Analyze query performance
SELECT TOP 20 * FROM SNOWFLAKE.ACCOUNT_USAGE.QUERY_HISTORY
WHERE START_TIME >= CURRENT_DATE() - INTERVAL '30 days'
ORDER BY CREDITS_USED DESC;

-- Update data quality thresholds
-- Review masking policy effectiveness
```

## References

- [Snowflake Documentation](https://docs.snowflake.com)
- [Snowflake Security Practices](https://docs.snowflake.com/en/user-guide/security-access-control.html)
- [Snowpipe Guide](https://docs.snowflake.com/en/user-guide/data-load-snowpipe.html)
- [dbt on Snowflake](https://docs.getdbt.com/reference/warehouse-setups/snowflake-setup)
- [Snowflake Cost Optimization](https://www.snowflake.com/en/optimize/)

## Support

For issues or questions:

1. Review logs in `logs/` directory
2. Check Snowflake Query History
3. Consult [Troubleshooting](#troubleshooting) section
4. Contact Cal-ITP Data Infrastructure team

## Version History

| Version | Date | Changes |
|---------|------|---------|
| 1.0 | 2026-02-21 | Initial production-ready release |
