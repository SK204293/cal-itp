# Building and Running the Cal-ITP Platform - Complete Guide

This comprehensive guide walks you through each phase of building and deploying the Cal-ITP data platform from scratch. Each phase builds on previous phases and should be completed in order.

## Table of Contents

- [Phase 1: AWS Foundation](#phase-1-aws-foundation)
- [Phase 2: Snowflake Setup](#phase-2-snowflake-setup)
- [Phase 3: Data Pipeline Deployment](#phase-3-data-pipeline-deployment)
- [Phase 4: dbt Deployment](#phase-4-dbt-deployment)
- [Phase 5: BI Setup](#phase-5-bi-setup)
- [Phase 6: Monitoring and Alerting](#phase-6-monitoring-and-alerting)
- [Verification Checklist](#verification-checklist)

## Phase 1: AWS Foundation

### Step 1.1: Bootstrap AWS Account

This step creates foundational AWS resources needed for the entire platform.

```bash
# Navigate to scripts directory
cd scripts/setup

# Run bootstrap script
bash 01_bootstrap_aws.sh dev us-west-2 calitp

# This creates:
# - S3 bucket for Terraform state
# - DynamoDB table for Terraform locks
# - S3 buckets for data pipeline
# - IAM policies
# - CloudWatch log groups
# - ECR repositories
```

Expected output:
```
=== Bootstrap Complete ===
Created resources:
  S3 State Bucket: calitp-terraform-state-{ACCOUNT_ID}-us-west-2
  DynamoDB Lock Table: calitp-terraform-locks-dev
  IAM Policy: calitp-terraform-policy-dev
  Data Bucket: calitp-data-dev-{ACCOUNT_ID}
```

### Step 1.2: Create AWS Secrets

Store sensitive credentials in AWS Secrets Manager:

```bash
# Snowflake credentials
aws secretsmanager create-secret \
  --name calitp/snowflake/account \
  --secret-string "your_account" \
  --region us-west-2

aws secretsmanager create-secret \
  --name calitp/snowflake/user \
  --secret-string "your_username" \
  --region us-west-2

aws secretsmanager create-secret \
  --name calitp/snowflake/password \
  --secret-string "your_password" \
  --region us-west-2

# Airtable credentials
aws secretsmanager create-secret \
  --name calitp/airtable/api-key \
  --secret-string "your_api_key" \
  --region us-west-2

aws secretsmanager create-secret \
  --name calitp/airtable/base-id \
  --secret-string "your_base_id" \
  --region us-west-2
```

### Step 1.3: Verify AWS Setup

```bash
# Test S3 state bucket
aws s3 ls calitp-terraform-state-* --region us-west-2

# Test DynamoDB lock table
aws dynamodb describe-table \
  --table-name calitp-terraform-locks-dev \
  --region us-west-2

# Test ECR repositories
aws ecr describe-repositories --region us-west-2

# Test Secrets Manager
aws secretsmanager list-secrets --region us-west-2
```

## Phase 2: Snowflake Setup

### Step 2.1: Deploy Snowflake Objects

This step creates all Snowflake databases, schemas, tables, and configurations.

```bash
# Navigate to setup scripts
cd scripts/setup

# Set environment variables
export SNOWFLAKE_ACCOUNT=your_account
export SNOWFLAKE_USER=your_username
export SNOWFLAKE_PASSWORD=your_password

# Run Snowflake deployment script
bash 02_deploy_snowflake.sh dev

# This creates:
# - Warehouses (COMPUTE_WH, DBT_WH, PROD_WH)
# - Databases (RAW, ANALYTICS)
# - Schemas (GTFS_SCHEDULE, GTFS_REALTIME, PAYMENTS, etc.)
# - File formats (Parquet, CSV, JSON)
# - Storage integration (S3)
# - External stages
# - Raw tables
```

Expected output:
```
=== Snowflake Deployment Complete ===
Created:
  Warehouses: COMPUTE_WH, DBT_WH
  Databases: RAW, ANALYTICS
  Schemas: 5 total
  Tables: 9 total
```

### Step 2.2: Configure Snowflake Storage Integration

The script generates an external ID needed for the AWS role. Copy it to your AWS role policy:

```bash
# Get the external ID from Snowflake
snowsql -a $SNOWFLAKE_ACCOUNT -u $SNOWFLAKE_USER -w COMPUTE_WH << 'EOF'
DESC STORAGE INTEGRATION s3_integration;
EOF

# Update your AWS role policy with the external ID
# Then test the integration in Snowflake:
LIST @RAW.gtfs_schedule_stage;  # Should show files from S3
```

### Step 2.3: Create Snowpipes

Snowpipes automatically load new files from S3. Create them in Snowflake:

```sql
-- GTFS Schedule Snowpipe
CREATE OR REPLACE PIPE RAW.gtfs_schedule_pipe
AUTO_INGEST = TRUE
AS
COPY INTO RAW.GTFS_SCHEDULE.STOPS
FROM @RAW.gtfs_schedule_stage/stops/
FILE_FORMAT = RAW.parquet_format
ON_ERROR = CONTINUE;

-- Verify Snowpipe
SHOW PIPES IN RAW;
SELECT SYSTEM$PIPE_STATUS('RAW.gtfs_schedule_pipe');
```

### Step 2.4: Verify Snowflake Setup

```bash
# Connect to Snowflake
snowsql -a $SNOWFLAKE_ACCOUNT -u $SNOWFLAKE_USER -w COMPUTE_WH

# Run verification queries
USE RAW;

-- Check databases
SHOW DATABASES;

-- Check tables
SHOW TABLES;

-- Check warehouses
SHOW WAREHOUSES;

-- Check Snowpipes
SHOW PIPES;

-- Check file formats
SHOW FILE FORMATS;

-- Check storage integrations
SHOW STORAGE INTEGRATIONS;
```

## Phase 3: Data Pipeline Deployment

### Step 3.1: Build Container Images

Build and push ECS container images to ECR:

```bash
cd scripts/setup

# Build all containers
bash 06_build_containers.sh us-west-2 all

# Or build specific service
bash 06_build_containers.sh us-west-2 gtfs-downloader

# This builds:
# - gtfs-downloader
# - airtable-extractor
# - dbt-runner
# - gtfs-rt-producer
# - payments-etl
```

Expected output:
```
=== Container Build and Push Complete ===
Services built: gtfs-downloader airtable-extractor ...
ECR Registry: {ACCOUNT_ID}.dkr.ecr.us-west-2.amazonaws.com
```

### Step 3.2: Deploy Infrastructure with Terraform

```bash
cd terraform

# Set environment variables
export AWS_PROFILE=calitp
export AWS_REGION=us-west-2
export TF_VAR_environment=dev

# Initialize Terraform
terraform init \
  -backend-config="bucket=calitp-terraform-state-{ACCOUNT_ID}-us-west-2" \
  -backend-config="key=dev/terraform.tfstate" \
  -backend-config="region=us-west-2" \
  -backend-config="dynamodb_table=calitp-terraform-locks-dev" \
  -backend-config="encrypt=true"

# Plan infrastructure changes
terraform plan \
  -var-file="environments/dev.tfvars" \
  -out=dev.tfplan

# Review the plan carefully

# Apply infrastructure
terraform apply dev.tfplan

# This creates:
# - VPC and networking
# - ECS cluster and services
# - S3 buckets and Snowpipe notifications
# - Kinesis data streams
# - CloudWatch alarms
# - IAM roles and policies
```

### Step 3.3: Verify ECS Services

```bash
# List ECS clusters
aws ecs list-clusters --region us-west-2

# Describe services
aws ecs describe-services \
  --cluster calitp-dev \
  --services calitp-gtfs-downloader \
  --region us-west-2

# View task logs
aws logs tail /ecs/calitp-gtfs-downloader --follow --region us-west-2

# Run a task manually
aws ecs run-task \
  --cluster calitp-dev \
  --task-definition calitp-gtfs-downloader \
  --region us-west-2
```

### Step 3.4: Deploy MWAA Airflow

```bash
cd scripts/setup

# Upload DAGs and configuration to MWAA
bash 05_deploy_airflow.sh dev us-west-2

# This uploads:
# - DAGs to S3
# - Plugins to S3
# - Requirements to S3
# - Configuration files
```

Expected output:
```
=== Airflow Deployment Complete ===
Deployed to MWAA:
  Environment: calitp-dev
  Region: us-west-2
  S3 Location: s3://calitp-mwaa-dev/dags/
```

## Phase 4: dbt Deployment

### Step 4.1: Install dbt Dependencies

```bash
cd dbt

# Install dbt packages
dbt deps

# This installs:
# - dbt-utils
# - dbt-audit-helper
# - dbt-expectations
```

### Step 4.2: Run dbt Seeds

Seeds are static reference data loaded from CSV:

```bash
cd dbt

# Run seeds
dbt seed \
  --target dev \
  --profiles-dir ./profiles

# This loads reference data for:
# - Agency mappings
# - Stop code translations
# - Route type definitions
```

### Step 4.3: Initial Full Refresh

Run all dbt models to populate the data warehouse:

```bash
cd dbt

# Compile models
dbt compile --target dev --profiles-dir ./profiles

# Run full refresh (build everything from scratch)
dbt run \
  --target dev \
  --profiles-dir ./profiles \
  --full-refresh \
  --threads 4

# This materializes:
# - Staging models (cleansing)
# - Intermediate models (calculations)
# - Mart models (analytics tables)
```

Expected output:
```
Running with dbt==1.7.1
Completed successfully

Done. PASS=42 WARN=0 FAIL=0 ERROR=0
```

### Step 4.4: Run dbt Tests

Data quality tests ensure data integrity:

```bash
cd dbt

# Run all tests
dbt test --target dev --profiles-dir ./profiles

# Run specific test
dbt test --select test_unique_stops_id

# Run tests with details
dbt test --store-failures
```

### Step 4.5: Generate Documentation

```bash
cd dbt

# Generate docs
dbt docs generate --target dev --profiles-dir ./profiles

# Serve docs locally
dbt docs serve

# Visit http://localhost:8000 to view
# Then stop with Ctrl+C
```

### Step 4.6: Check Source Freshness

```bash
cd dbt

# Check that source data is fresh
dbt source freshness --target dev --profiles-dir ./profiles

# Expected output shows freshness status for each source
```

## Phase 5: BI Setup

### Step 5.1: Configure Tableau

If using Tableau Server:

```bash
# Create Tableau server connection to Snowflake
# Server: {account}.snowflakecomputing.com
# Database: ANALYTICS
# Schema: PROD
# Username: tableau_service_account
# Password: (from Secrets Manager)
```

### Step 5.2: Publish Data Sources

```bash
# From Tableau Desktop:
# 1. Connect to Snowflake ANALYTICS.PROD schema
# 2. Create data sources for key tables:
#    - fct_rides
#    - fct_trips
#    - dim_stops
#    - dim_routes
# 3. Publish to Tableau Server
```

### Step 5.3: Create Dashboards

```
Standard dashboards:
1. Data Quality Dashboard
   - Record counts by table
   - Data freshness
   - ETL execution status

2. Operations Dashboard
   - GTFS coverage
   - Vehicle realtime coverage
   - Fare payment volumes

3. Performance Dashboard
   - Ride metrics by agency
   - Trip completion rates
   - Payment processing times
```

## Phase 6: Monitoring and Alerting

### Step 6.1: CloudWatch Dashboards

Create a comprehensive CloudWatch dashboard:

```bash
# View CloudWatch dashboards
aws cloudwatch list-dashboards --region us-west-2

# Key metrics to monitor:
# - ECS task success/failure rates
# - S3 object count
# - Snowflake query execution time
# - Data freshness by pipeline
```

### Step 6.2: SNS Topics and Alarms

```bash
# Create SNS topic for alerts
aws sns create-topic --name calitp-alerts --region us-west-2

# Subscribe to topic
aws sns subscribe \
  --topic-arn arn:aws:sns:us-west-2:{ACCOUNT}:calitp-alerts \
  --protocol email \
  --notification-endpoint your@email.com

# Create CloudWatch alarms
aws cloudwatch put-metric-alarm \
  --alarm-name calitp-ecs-task-failures \
  --alarm-description "Alert on ECS task failures" \
  --metric-name TaskFailures \
  --namespace AWS/ECS \
  --statistic Sum \
  --period 300 \
  --threshold 1 \
  --comparison-operator GreaterThanOrEqualToThreshold \
  --alarm-actions arn:aws:sns:us-west-2:{ACCOUNT}:calitp-alerts
```

### Step 6.3: Snowflake Resource Monitors

```sql
-- Create resource monitor to track compute
CREATE OR REPLACE RESOURCE MONITOR compute_monitor
CREDIT_QUOTA = 1000
TRIGGERS
  ON 75 PERCENT DO NOTIFY
  ON 100 PERCENT DO SUSPEND;

-- Assign to warehouse
ALTER WAREHOUSE COMPUTE_WH SET RESOURCE_MONITOR = compute_monitor;

-- View usage
SELECT * FROM SNOWFLAKE.ACCOUNT_USAGE.WAREHOUSE_METERING_HISTORY
WHERE WAREHOUSE_NAME = 'COMPUTE_WH'
ORDER BY START_TIME DESC;
```

### Step 6.4: Data Quality Checks

Run data quality validation:

```bash
# Run data quality checks
cd scripts/validation

python3 run_data_quality_checks.py

# Run pipeline reconciliation
python3 reconcile_pipelines.py

# Expected output shows status of:
# - dbt tests
# - Source freshness
# - Snowpipe status
# - Table row counts
```

## Verification Checklist

After completing all phases, verify everything is working:

### AWS Infrastructure
- [ ] S3 buckets created and accessible
- [ ] ECR repositories contain images
- [ ] ECS services are running
- [ ] CloudWatch logs show activity
- [ ] IAM roles have correct permissions
- [ ] Secrets Manager contains credentials

### Snowflake
- [ ] Can connect with SnowSQL
- [ ] All warehouses are created
- [ ] All databases exist
- [ ] All schemas are created
- [ ] Tables are created
- [ ] Snowpipes are in RUNNING state
- [ ] Storage integration is configured

### Data Pipeline
- [ ] GTFS downloader pod runs successfully
- [ ] Airtable extractor pod runs successfully
- [ ] S3 contains parquet files
- [ ] Snowpipes load files into Snowflake
- [ ] Row counts increase over time
- [ ] CloudWatch logs show no errors

### dbt Models
- [ ] All models compile without errors
- [ ] All tests pass
- [ ] Staging models produce correct row counts
- [ ] Mart models have expected structure
- [ ] Documentation generated successfully
- [ ] dbt test results are green

### Airflow DAGs
- [ ] MWAA environment is running
- [ ] DAGs appear in Airflow UI
- [ ] DAGs parse without errors
- [ ] Scheduled DAGs trigger at expected times
- [ ] Logs show successful executions

### Monitoring
- [ ] CloudWatch dashboard displays metrics
- [ ] SNS topics are configured
- [ ] Email alerts received
- [ ] Snowflake resource monitor set
- [ ] Data quality checks pass

### Integration Tests

Run end-to-end integration tests:

```bash
# 1. Verify GTFS data flow
snowsql -a $SNOWFLAKE_ACCOUNT -u $SNOWFLAKE_USER -w COMPUTE_WH << 'EOF'
SELECT COUNT(*) as stops_count FROM RAW.GTFS_SCHEDULE.STOPS;
-- Should return > 0
EOF

# 2. Verify dbt transformations
snowsql -a $SNOWFLAKE_ACCOUNT -u $SNOWFLAKE_USER -w COMPUTE_WH << 'EOF'
SELECT COUNT(*) as fct_count FROM ANALYTICS.PROD.fct_routes;
-- Should return > 0
EOF

# 3. Verify Airflow DAG execution
# Visit MWAA web UI and check DAG execution history

# 4. Verify data freshness
cd scripts/validation
python3 run_data_quality_checks.py
# Should show all checks PASSED
```

## Success Criteria

Your deployment is successful when:

1. Data automatically flows from sources to Snowflake
2. dbt models transform data correctly
3. Snowflake tables are populated and tested
4. Airflow orchestrates all workflows
5. Monitoring alerts are active
6. Team can query data from BI tools
7. All documentation is up to date

## Troubleshooting During Deployment

### If ECS tasks fail
```bash
# Check task logs
aws logs tail /ecs/calitp-gtfs-downloader --follow

# Check task definition
aws ecs describe-task-definition --task-definition calitp-gtfs-downloader

# Check service status
aws ecs describe-services --cluster calitp-dev --services calitp-gtfs-downloader
```

### If Snowpipe doesn't load files
```sql
-- Check Snowpipe status
SHOW PIPES;
DESC PIPE RAW.gtfs_schedule_pipe;
SELECT SYSTEM$PIPE_STATUS('RAW.gtfs_schedule_pipe');

-- Check copy history
SELECT * FROM TABLE(snowflake.information_schema.copy_history())
WHERE PIPE_NAME = 'RAW.gtfs_schedule_pipe'
ORDER BY LAST_LOAD_TIME DESC;
```

### If dbt tests fail
```bash
cd dbt
# Run with debug output
dbt test --debug

# Store failures for inspection
dbt test --store-failures
snowsql -a $SNOWFLAKE_ACCOUNT -u $SNOWFLAKE_USER -w COMPUTE_WH
SELECT * FROM dbt_internal_errors;
```

## Next Steps After Deployment

1. **Schedule regular backups** of Snowflake databases
2. **Configure disaster recovery** procedures
3. **Set up production monitoring** dashboards
4. **Train team** on platform usage
5. **Document runbooks** for common operations
6. **Establish on-call rotation** for support
7. **Plan capacity management** strategy

Congratulations on deploying the Cal-ITP data platform!
