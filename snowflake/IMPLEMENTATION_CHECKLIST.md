# Cal-ITP Snowflake Implementation Checklist

## Pre-Deployment Setup

### AWS Infrastructure
- [ ] S3 bucket created: `s3://calitp-data-staged/`
- [ ] S3 subdirectories created:
  - [ ] gtfs_schedule/
  - [ ] gtfs_rt/vehicle_positions/
  - [ ] gtfs_rt/trip_updates/
  - [ ] gtfs_rt/service_alerts/
  - [ ] airtable/
  - [ ] payments/
  - [ ] transit_database/
  - [ ] elavon/
  - [ ] benefits/
- [ ] S3 bucket versioning enabled
- [ ] S3 block public access configured
- [ ] IAM role created: `snowflake-calitp-role`
- [ ] IAM role has S3 bucket permissions:
  ```json
  {
    "Effect": "Allow",
    "Action": [
      "s3:GetObject",
      "s3:GetObjectVersion",
      "s3:ListBucket",
      "s3:GetBucketVersioning"
    ],
    "Resource": [
      "arn:aws:s3:::calitp-data-staged",
      "arn:aws:s3:::calitp-data-staged/*"
    ]
  }
  ```

### Snowflake Setup
- [ ] Snowflake account created
- [ ] ACCOUNTADMIN user created
- [ ] Snowflake CLI (snowsql) installed
- [ ] Snowflake credentials configured in `~/.snowsql/config`
- [ ] Test connection: `snowsql -a <account> -u <user> --test`

### Local Environment
- [ ] Repository cloned to local machine
- [ ] `run_all.sh` is executable: `chmod +x run_all.sh`
- [ ] Logs directory will be created automatically
- [ ] Git configured for version control

## Deployment Process

### Phase 1: Database Initialization

```bash
# From snowflake/ directory
./run_all.sh xy12345.us-west-2 admin_user TRANSFORM_WH
```

- [ ] Script execution started successfully
- [ ] All 13 DDL scripts executed
- [ ] No failures reported in final summary
- [ ] Log file created: `logs/snowflake_ddl_YYYYMMDD_HHMMSS.log`
- [ ] Review log for any warnings

### Phase 2: Post-Deployment Configuration

#### Storage Integration Setup
```sql
-- Run in Snowflake
DESC STORAGE INTEGRATION S3_CALITP_INTEGRATION;
```
- [ ] Copy STORAGE_AWS_IAM_USER_ARN
- [ ] Copy STORAGE_AWS_EXTERNAL_ID
- [ ] Update AWS IAM role trust policy

**AWS IAM Trust Relationship:**
```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Principal": {
        "AWS": "<STORAGE_AWS_IAM_USER_ARN>"
      },
      "Action": "sts:AssumeRole",
      "Condition": {
        "StringEquals": {
          "sts:ExternalId": "<STORAGE_AWS_EXTERNAL_ID>"
        }
      }
    }
  ]
}
```

- [ ] Trust policy updated in AWS
- [ ] Test S3 access: `SHOW STAGES;` in Snowflake

#### S3 Event Notifications
- [ ] Enable S3 bucket event notifications
- [ ] Configure SNS topic for S3 events
- [ ] S3 notifications point to SNS
- [ ] Test with: `ALTER PIPE <pipe_name> REFRESH;`

#### Raw Table Creation
- [ ] Create raw data tables in CALITP_PROD.RAW schema
  - [ ] GTFS_SCHEDULE_ROUTES
  - [ ] GTFS_SCHEDULE_STOPS
  - [ ] GTFS_SCHEDULE_TRIPS
  - [ ] GTFS_SCHEDULE_STOP_TIMES
  - [ ] GTFS_SCHEDULE_CALENDAR
  - [ ] GTFS_SCHEDULE_SHAPES
  - [ ] GTFS_SCHEDULE_AGENCY
  - [ ] GTFS_RT_VEHICLE_POSITIONS
  - [ ] GTFS_RT_TRIP_UPDATES
  - [ ] GTFS_RT_SERVICE_ALERTS
  - [ ] AIRTABLE_ORGANIZATIONS
  - [ ] AIRTABLE_GTFS_DATASETS
  - [ ] AIRTABLE_SERVICES
  - [ ] AIRTABLE_QUALITY_ISSUES
  - [ ] PAYMENTS_RIDES
  - [ ] PAYMENTS_AUTHORIZATIONS
  - [ ] PAYMENTS_SETTLEMENTS

#### Enable Tasks
```sql
ALTER TASK PROCESS_GTFS_SCHEDULE_TASK RESUME;
ALTER TASK PROCESS_GTFS_RT_AGGREGATION_TASK RESUME;
ALTER TASK PROCESS_AIRTABLE_SCD_TASK RESUME;
ALTER TASK REFRESH_ANALYTICS_VIEWS_TASK RESUME;
ALTER TASK CLEANUP_RAW_DATA_TASK RESUME;
```

- [ ] All tasks resumed
- [ ] Task status verified: `SHOW TASKS;`

### Phase 3: Data Ingestion Testing

#### Test Snowpipe Manually
```sql
-- Manually trigger pipe refresh
ALTER PIPE GTFS_SCHEDULE_ROUTES_PIPE REFRESH;

-- Monitor progress
SELECT * FROM TABLE(INFORMATION_SCHEMA.PIPE_USAGE_HISTORY());
```

- [ ] Upload test data to S3
- [ ] Verify Snowpipe ingestion started
- [ ] Check GTFS_SCHEDULE_ROUTES table for data
- [ ] Verify no errors in pipe history

#### Test All Pipes
- [ ] GTFS_SCHEDULE_ROUTES_PIPE
- [ ] GTFS_SCHEDULE_STOPS_PIPE
- [ ] GTFS_SCHEDULE_TRIPS_PIPE
- [ ] GTFS_SCHEDULE_STOP_TIMES_PIPE
- [ ] GTFS_SCHEDULE_CALENDAR_PIPE
- [ ] GTFS_SCHEDULE_SHAPES_PIPE
- [ ] GTFS_SCHEDULE_AGENCY_PIPE
- [ ] GTFS_RT_VEHICLE_POSITIONS_PIPE
- [ ] GTFS_RT_TRIP_UPDATES_PIPE
- [ ] GTFS_RT_SERVICE_ALERTS_PIPE
- [ ] AIRTABLE_ORGANIZATIONS_PIPE
- [ ] AIRTABLE_GTFS_DATASETS_PIPE
- [ ] AIRTABLE_SERVICES_PIPE
- [ ] AIRTABLE_QUALITY_ISSUES_PIPE
- [ ] PAYMENTS_RIDES_PIPE
- [ ] PAYMENTS_AUTHORIZATIONS_PIPE
- [ ] PAYMENTS_SETTLEMENTS_PIPE

### Phase 4: dbt Project Integration

#### Setup dbt
- [ ] dbt project created with `dbt init`
- [ ] profiles.yml configured with Snowflake connection
- [ ] Test connection: `dbt debug`
- [ ] Configure dbt_project.yml:
  - [ ] models.calitp.staging.materialized = 'view'
  - [ ] models.calitp.intermediate.materialized = 'table'
  - [ ] models.calitp.marts.materialized = 'table'

#### dbt Models
- [ ] Staging layer models created
- [ ] Intermediate layer models created
- [ ] Mart models created
- [ ] dbt_project.yml paths configured
- [ ] models/staging/ directory structure
- [ ] models/intermediate/ directory structure
- [ ] models/marts/ directory structure

#### dbt Cloud Setup (Optional)
- [ ] dbt Cloud account created
- [ ] Git repository connected
- [ ] dbt Cloud credentials generated
- [ ] Snowflake connection configured in dbt Cloud
- [ ] DBT_PROD_ROLE granted to dbt user
- [ ] DBT_DEV_ROLE granted to dbt dev user
- [ ] Production job scheduled
- [ ] Development environment configured

### Phase 5: Role and User Management

#### Create Users
```sql
CREATE USER IF NOT EXISTS data_engineer_user;
CREATE USER IF NOT EXISTS analytics_engineer_user;
CREATE USER IF NOT EXISTS analyst_user;
CREATE USER IF NOT EXISTS dbt_cloud_prod_user;
CREATE USER IF NOT EXISTS dbt_cloud_dev_user;
CREATE USER IF NOT EXISTS airflow_user;
CREATE USER IF NOT EXISTS tableau_service_account;
```

- [ ] DATA_ENGINEER user created and granted role
- [ ] ANALYTICS_ENGINEER user created and granted role
- [ ] ANALYST user created and granted role
- [ ] DBT_PROD_ROLE assigned to dbt cloud prod user
- [ ] DBT_DEV_ROLE assigned to dbt cloud dev user
- [ ] AIRFLOW_ROLE assigned to airflow user
- [ ] TABLEAU_SERVICE role assigned to tableau account

#### Test Role Access
```sql
-- Switch to each role and test access
USE ROLE DATA_ENGINEER;
SELECT * FROM CALITP_PROD.RAW.GTFS_SCHEDULE_ROUTES LIMIT 1;

USE ROLE ANALYST;
SELECT * FROM CALITP_PROD.ANALYTICS.V_DAILY_RIDERSHIP LIMIT 1;
```

- [ ] DATA_ENGINEER can access raw schema
- [ ] ANALYTICS_ENGINEER can access marts
- [ ] ANALYST can query analytics views
- [ ] TABLEAU_SERVICE can query marts
- [ ] dbt roles have appropriate warehouse access

### Phase 6: Monitoring and Alerting

#### Verify Alerts Created
```sql
SHOW ALERTS;
```

- [ ] STALE_FEEDS_ALERT created
- [ ] HIGH_CREDIT_USAGE_ALERT created
- [ ] PIPELINE_FAILURE_ALERT created
- [ ] DATA_QUALITY_ALERT created

#### Setup Alert Actions
- [ ] Email notifications configured (if available)
- [ ] PagerDuty integration (optional)
- [ ] Slack integration (optional)
- [ ] Webhook callbacks (optional)

#### Verify Monitoring Tables
```sql
SELECT * FROM CALITP_PROD.ADMIN.ALERT_AUDIT_LOG;
SELECT * FROM CALITP_PROD.ADMIN.FEED_STALENESS_METRICS;
SELECT * FROM CALITP_PROD.ADMIN.PIPELINE_EXECUTION_LOG;
```

- [ ] Monitoring tables populated
- [ ] Alert history logging works
- [ ] Data quality metrics accessible

### Phase 7: Tableau Integration

#### Configure Tableau Connection
- [ ] Tableau Server/Cloud account available
- [ ] Snowflake connector installed
- [ ] Service account created (TABLEAU_SERVICE)
- [ ] Test connection to CALITP_PROD

#### Create Data Sources
- [ ] Create data source for MART_GTFS tables
- [ ] Create data source for MART_GTFS_RT tables
- [ ] Create data source for MART_PAYMENTS tables
- [ ] Create data source for ANALYTICS views
- [ ] Publish data sources

#### Create Dashboards
- [ ] Operational dashboard (GTFS schedule)
- [ ] Realtime monitoring dashboard
- [ ] Payment analytics dashboard
- [ ] Quality and health dashboard

### Phase 8: Masking Policy Validation

#### Test Masking by Role
```sql
-- As ANALYST role (should see masked data)
USE ROLE ANALYST;
SELECT CUSTOMER_EMAIL FROM CALITP_PROD.MART_PAYMENTS.FCT_RIDES LIMIT 1;
-- Result: ***@***.***

-- As DATA_ENGINEER role (should see unmasked)
USE ROLE DATA_ENGINEER;
SELECT CUSTOMER_EMAIL FROM CALITP_PROD.MART_PAYMENTS.FCT_RIDES LIMIT 1;
-- Result: customer@example.com
```

- [ ] Email masking works for analysts
- [ ] Phone masking works for analysts
- [ ] Payment token masking works
- [ ] Admin users see unmasked data
- [ ] Audit log shows masking applied

### Phase 9: Documentation and Training

- [ ] README.md reviewed by team
- [ ] Architecture diagram created
- [ ] Data flow documented
- [ ] SQL guidelines documented
- [ ] Security policies documented
- [ ] Runbook created for common tasks
- [ ] Team training session completed
- [ ] On-call procedures documented

### Phase 10: Performance Baseline

#### Establish Metrics
```sql
-- Query performance baseline
SELECT TOP 20 *
FROM SNOWFLAKE.ACCOUNT_USAGE.QUERY_HISTORY
WHERE START_TIME >= CURRENT_DATE() - INTERVAL '7 days'
ORDER BY EXECUTION_TIME DESC;

-- Credit usage baseline
SELECT SUM(CREDITS_USED) as total_credits
FROM SNOWFLAKE.ACCOUNT_USAGE.METERING_HISTORY
WHERE DATE_TRUNC('DAY', START_TIME) = CURRENT_DATE();

-- Warehouse performance
SELECT WAREHOUSE_NAME, SUM(CREDITS_USED)
FROM SNOWFLAKE.ACCOUNT_USAGE.METERING_HISTORY
WHERE DATE_TRUNC('DAY', START_TIME) = CURRENT_DATE()
GROUP BY WAREHOUSE_NAME;
```

- [ ] Query performance baseline established
- [ ] Credit usage baseline documented
- [ ] Warehouse usage patterns documented
- [ ] Performance SLAs defined

## Post-Deployment Validation

### Data Quality Checks
- [ ] Row counts match source expectations
- [ ] No unexpected nulls in key columns
- [ ] Timestamps are recent (data freshness)
- [ ] No duplicate records in raw tables
- [ ] Primary keys are unique

### Pipeline Health
```sql
SELECT * FROM TABLE(INFORMATION_SCHEMA.PIPE_USAGE_HISTORY());
SELECT * FROM TABLE(INFORMATION_SCHEMA.TASK_HISTORY());
SELECT * FROM TABLE(INFORMATION_SCHEMA.DYNAMIC_TABLE_REFRESH_HISTORY());
```

- [ ] All pipes ingesting data successfully
- [ ] No pipe errors in last 24 hours
- [ ] Task execution times within SLA
- [ ] Dynamic tables refreshing as expected
- [ ] No failed dynamic table refreshes

### Security Validation
- [ ] Roles have appropriate permissions
- [ ] No overprivileged user roles
- [ ] Masking policies applied correctly
- [ ] Service accounts have minimal grants
- [ ] Admin access is restricted

### Cost Monitoring
```sql
SELECT * FROM SNOWFLAKE.ACCOUNT_USAGE.METERING_HISTORY
WHERE DATE_TRUNC('DAY', START_TIME) >= CURRENT_DATE() - INTERVAL '7 days';
```

- [ ] Daily credit usage tracked
- [ ] No unexpected cost spikes
- [ ] Warehouse costs align with budget
- [ ] Transient schema cleanup working
- [ ] Archive strategy implemented

## Ongoing Maintenance

### Daily Tasks
- [ ] Monitor alert dashboard
- [ ] Check pipe ingestion status
- [ ] Verify task execution success
- [ ] Review error logs

### Weekly Tasks
- [ ] Review credit usage summary
- [ ] Check dynamic table refresh latency
- [ ] Validate data freshness metrics
- [ ] Review user access requests

### Monthly Tasks
- [ ] Analyze query performance trends
- [ ] Review and update cost projections
- [ ] Update masking policies as needed
- [ ] Perform backup/recovery test
- [ ] Review security audit logs

## Sign-Off

- [ ] Infrastructure Lead: _________________ Date: _______
- [ ] Data Engineering Lead: _________________ Date: _______
- [ ] Security Team: _________________ Date: _______
- [ ] Operations Team: _________________ Date: _______

## Notes

Add any implementation-specific notes, customizations, or deviations here:

____________________________________________________________________

____________________________________________________________________

____________________________________________________________________

____________________________________________________________________
