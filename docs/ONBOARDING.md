# Cal-ITP AWS/Snowflake Platform - Onboarding Guide

Welcome to the Cal-ITP data platform team! This comprehensive guide will help you get started with our modern data infrastructure built on AWS, Snowflake, and dbt.

## Table of Contents

1. [Welcome](#welcome)
2. [Prerequisites](#prerequisites)
3. [Architecture Overview](#architecture-overview)
4. [Getting Started](#getting-started)
5. [Development Workflow](#development-workflow)
6. [Key Concepts](#key-concepts)
7. [Troubleshooting](#troubleshooting)
8. [Team Contacts](#team-contacts)

## Welcome

The Cal-ITP data platform is a cloud-native, fully automated data infrastructure serving multiple California public transit agencies. We use:

- **AWS** for infrastructure, compute, and data storage
- **Snowflake** as our data warehouse
- **dbt** for data transformation and modeling
- **Apache Airflow (MWAA)** for orchestration
- **ECS Fargate** for containerized ETL workloads
- **GitHub Actions** for CI/CD

This guide assumes you have software engineering experience and familiarity with command-line tools.

## Prerequisites

### Required Software

Install these tools before getting started:

1. **AWS CLI v2** - Manage AWS resources
   ```bash
   # macOS with Homebrew
   brew install awscliv2

   # or download from https://aws.amazon.com/cli/
   ```

2. **SnowSQL CLI** - Connect to Snowflake
   ```bash
   # Install from https://docs.snowflake.com/en/user-guide/snowsql-install-config.html
   ```

3. **Terraform v1.5+** - Infrastructure as Code
   ```bash
   brew install terraform
   terraform version  # Should be >= 1.5.0
   ```

4. **Python 3.11+** - Data transformation and scripting
   ```bash
   brew install python@3.11
   python3 --version
   ```

5. **Docker Desktop** - Container development
   ```bash
   # Download from https://www.docker.com/products/docker-desktop
   ```

6. **dbt-snowflake** - Data modeling
   ```bash
   pip install dbt-snowflake==1.7.1
   dbt --version
   ```

7. **Git** - Version control
   ```bash
   git --version
   ```

### AWS Access

You need AWS credentials with appropriate permissions:

1. Obtain AWS Access Key ID and Secret Access Key from your team lead
2. Configure credentials:
   ```bash
   aws configure --profile calitp
   # Follow prompts to enter credentials
   ```
3. Verify access:
   ```bash
   aws sts get-caller-identity --profile calitp
   ```

### Snowflake Access

1. Obtain Snowflake credentials (account, username, password)
2. Test connection:
   ```bash
   snowsql -a your_account -u your_username -w compute_wh -d raw
   ```

### GitHub Access

1. Fork or clone the repository:
   ```bash
   git clone https://github.com/cal-itp/data-infra.git
   cd data-infra
   ```

2. Set up SSH keys (optional but recommended):
   ```bash
   ssh-keygen -t ed25519 -C "your_email@example.com"
   # Add public key to GitHub Settings > SSH Keys
   ```

## Architecture Overview

### High-Level Architecture

```
Data Sources
├── GTFS Schedule Feeds
├── GTFS Real-Time Feeds
├── Payment Systems (Littlepay)
└── Reference Data (Airtable)
        ↓
    AWS Infrastructure
    ├── S3 (Data Lake)
    ├── ECS Fargate (ETL)
    ├── Kinesis (Streaming)
    └── Lambda/MWAA (Orchestration)
        ↓
    Snowflake Data Warehouse
    ├── RAW (ingested data)
    ├── STAGING (cleansed data)
    └── PROD (analytic models)
        ↓
    BI Tools & Applications
    ├── Tableau
    ├── Looker
    └── Custom APIs
```

### Key Components

- **Data Ingestion Layer**: ECS containers download/extract data and upload to S3
- **Raw Layer**: Snowpipe automatically loads data from S3
- **Transformation Layer**: dbt models transform raw data into analytics-ready format
- **Orchestration**: MWAA DAGs schedule and coordinate all workflows
- **Real-Time**: Kinesis streams handle continuous GTFS-RT data

## Getting Started

### Step 1: Clone Repository

```bash
git clone https://github.com/cal-itp/data-infra.git
cd data-infra/calitp-snowflake
```

### Step 2: Set Up Environment Variables

Create a `.env` file in your project root:

```bash
# AWS
export AWS_PROFILE=calitp
export AWS_REGION=us-west-2

# Snowflake
export SNOWFLAKE_ACCOUNT=your_account
export SNOWFLAKE_USER=your_username
export SNOWFLAKE_PASSWORD=your_password
export SNOWFLAKE_DATABASE=RAW
export SNOWFLAKE_WAREHOUSE=COMPUTE_WH

# dbt
export DBT_TARGET=dev
export DBT_PROFILES_DIR=./dbt/profiles
```

### Step 3: Configure AWS Credentials

```bash
aws configure --profile calitp
# Enter your AWS Access Key ID, Secret Access Key, region, and output format
```

### Step 4: Configure Snowflake Access

Test your Snowflake connection:

```bash
snowsql -a $SNOWFLAKE_ACCOUNT -u $SNOWFLAKE_USER -w COMPUTE_WH
# Type password when prompted
SELECT CURRENT_USER(), CURRENT_DATABASE();
```

### Step 5: Install dbt Packages

```bash
cd dbt
dbt deps
cd ..
```

### Step 6: Verify Installation

```bash
# Check dbt
dbt debug --profiles-dir ./dbt/profiles

# Check Terraform
terraform version

# Check Docker
docker --version

# Check AWS CLI
aws sts get-caller-identity --profile calitp
```

## Development Workflow

### Creating Feature Branches

Always create a branch for your work:

```bash
git checkout -b feature/description-of-change
```

Branch naming conventions:
- `feature/` - New features
- `fix/` - Bug fixes
- `docs/` - Documentation
- `refactor/` - Code refactoring
- `test/` - Test additions

### Working with dbt Models

#### Structure

```
dbt/
├── models/
│   ├── staging/      # Raw data transformed to consistent format
│   ├── intermediate/ # Intermediate calculations
│   └── marts/        # Final analytics-ready tables
├── tests/            # dbt tests and assertions
├── seeds/            # Static reference data (CSV files)
├── macros/           # Reusable SQL functions
└── dbt_project.yml   # dbt configuration
```

#### Creating a New Model

```bash
# 1. Create SQL file in appropriate directory
cat > dbt/models/staging/stg_stops.sql << 'EOF'
{{ config(
    materialized='table',
    schema='staging'
) }}

select
    stop_id,
    stop_name,
    stop_lat,
    stop_lon,
    _load_ts
from {{ source('raw', 'stops') }}
where _load_ts >= dateadd(day, -7, current_date)
EOF

# 2. Run the model
dbt run --select stg_stops

# 3. Test the model
dbt test --select stg_stops

# 4. Document the model (add to models/staging/schema.yml)
```

#### Running dbt Commands

```bash
cd dbt

# Parse and compile all models
dbt compile

# Run all models
dbt run

# Run specific model
dbt run --select model_name

# Run models with specific tag
dbt run --select tag:daily

# Run with full refresh (rebuild from scratch)
dbt run --full-refresh

# Run tests
dbt test

# Check source freshness
dbt source freshness

# Generate documentation
dbt docs generate
dbt docs serve  # View at http://localhost:8000
```

### Working with Terraform

#### Structure

```
terraform/
├── main.tf           # Main infrastructure
├── variables.tf      # Variable definitions
├── outputs.tf        # Output definitions
├── environments/
│   ├── dev.tfvars
│   ├── staging.tfvars
│   └── prod.tfvars
└── modules/          # Reusable modules
```

#### Planning Changes

```bash
cd terraform

# Initialize (first time only)
terraform init

# Plan changes
terraform plan -var-file=environments/dev.tfvars -out=dev.tfplan

# Review the plan output carefully!
```

#### Applying Changes

```bash
# Apply the planned changes
terraform apply dev.tfplan

# View outputs
terraform output
```

### Making a Pull Request

1. **Push your branch**:
   ```bash
   git push origin feature/your-feature-name
   ```

2. **Create PR on GitHub**
   - Clear description of changes
   - Link any related issues
   - Assign reviewers

3. **CI checks will run automatically**:
   - dbt compilation and tests
   - Terraform validation and planning
   - SQL linting with sqlfluff
   - Container builds (if applicable)

4. **Address feedback from reviewers**

5. **Merge when approved**

## Key Concepts

### Snowpipe Auto-Ingest

Snowpipe automatically loads new files from S3 into Snowflake:

- Files are loaded within minutes of appearing in S3
- Status can be checked: `SELECT * FROM TABLE(snowflake.information_schema.copy_history());`
- No manual intervention required once configured

### Snowflake Streams and Tasks

- **Streams** track changes to tables for CDC (Change Data Capture)
- **Tasks** execute SQL on schedules
- Useful for incremental transformations

Example:
```sql
CREATE STREAM orders_stream ON TABLE orders;
CREATE TASK process_new_orders
  WAREHOUSE = COMPUTE_WH
  SCHEDULE = 'USING CRON 0 * * * * UTC'
AS
  INSERT INTO orders_processed
  SELECT * FROM orders_stream WHERE metadata$action = 'INSERT';
```

### dbt Materialization Strategies

- **Views**: Virtual tables, no storage cost, slower queries
- **Tables**: Materialized tables, storage cost, faster queries
- **Incremental**: Only process new data since last run
- **Snapshots**: Track changes over time (type-2 slowly changing dimensions)

Choose materialization based on:
- Query frequency and volume
- Data change frequency
- Storage costs vs query performance

### Airflow DAGs

DAGs (Directed Acyclic Graphs) orchestrate workflows:

```python
# Example DAG structure
from airflow import DAG
from airflow.operators.python import PythonOperator
from datetime import datetime, timedelta

default_args = {
    'owner': 'data-team',
    'retries': 1,
    'retry_delay': timedelta(minutes=5),
}

with DAG(
    'daily_gtfs_refresh',
    default_args=default_args,
    schedule_interval='0 2 * * *',  # 2 AM daily
    start_date=datetime(2024, 1, 1),
) as dag:

    download_task = PythonOperator(
        task_id='download_gtfs',
        python_callable=download_gtfs_feeds,
    )

    dbt_run_task = PythonOperator(
        task_id='run_dbt',
        python_callable=run_dbt_models,
    )

    download_task >> dbt_run_task
```

## Troubleshooting

### Common Issues and Solutions

#### dbt Compilation Fails

```
Error: 'source' is not defined
```

Solution: Ensure your `sources.yml` is configured properly:

```yaml
version: 2

sources:
  - name: raw
    database: RAW
    schema: GTFS_SCHEDULE
    tables:
      - name: stops
        columns:
          - name: stop_id
            tests:
              - unique
              - not_null
```

#### Snowflake Connection Refused

```bash
# Test connection with SnowSQL
snowsql -a your_account -u your_user -w COMPUTE_WH

# If it fails, check:
# 1. Account name is correct
# 2. Username is correct
# 3. Password is correct
# 4. IP is allowed in Snowflake network policy
```

#### Docker Build Fails

```bash
# Clear Docker cache and rebuild
docker system prune -a
docker build -t calitp-gtfs-downloader ecs/containers/gtfs-downloader/

# Check Dockerfile syntax
docker build --dry-run -t calitp-gtfs-downloader ecs/containers/gtfs-downloader/
```

#### Terraform State Lock

```bash
# View lock state
terraform force-unlock LOCK_ID

# Usually resolved by waiting or manual unlock in DynamoDB
```

### Getting Help

1. **Check the docs**: Review `docs/STEP_BY_STEP_GUIDE.md`
2. **Search issues**: Look for similar problems on GitHub
3. **Ask team**: Reach out in Slack #data-platform channel
4. **Read logs**:
   - dbt: `dbt logs --debug`
   - Snowflake: Check `SNOWFLAKE.ACCOUNT_USAGE` views
   - AWS: CloudWatch Logs

### Snowpipe Status Checks

```sql
-- Check Snowpipe status
SELECT
    pipe_name,
    notification_channel,
    last_notification_channel_error_message,
    credits_used,
    bytes_inserted,
    files_inserted,
    last_run_time
FROM TABLE(snowflake.information_schema.pipe_execution_stats())
WHERE last_run_time > CURRENT_TIMESTAMP - INTERVAL '24 hours'
ORDER BY last_run_time DESC;

-- Check copy history
SELECT
    file_name,
    status,
    rows_loaded,
    first_error_message,
    last_load_time
FROM snowflake.account_usage.copy_history
WHERE last_load_time > CURRENT_TIMESTAMP - INTERVAL '24 hours'
ORDER BY last_load_time DESC;
```

### Debugging Failed DAGs

In Airflow UI:

1. Click on the DAG that failed
2. View logs of individual tasks
3. Common issues:
   - Missing environment variables
   - AWS credential expiration
   - Snowflake warehouse suspended
   - Source data not available

### Running dbt Tests Locally

```bash
cd dbt

# Run all tests
dbt test

# Run specific test
dbt test --select test_name

# Test with details
dbt test --store-failures  # Creates _dbt_internal_errors table

# Test in debug mode
dbt debug
dbt parse
```

## Team Contacts

### Data Engineering Team

| Role | Name | Slack | Email |
|------|------|-------|-------|
| Lead | Data Lead | @data-lead | lead@calitp.org |
| Engineer | Engineer 1 | @engineer-1 | engineer1@calitp.org |
| Engineer | Engineer 2 | @engineer-2 | engineer2@calitp.org |
| Analyst | Data Analyst | @analyst | analyst@calitp.org |

### Key Contacts

- **Infrastructure Issues**: @data-lead
- **Data Quality**: @analyst
- **dbt Questions**: #dbt channel
- **AWS Questions**: #cloud-platform channel
- **Urgent Issues**: Page on-call engineer (details in Slack)

### Useful Resources

- [dbt Documentation](https://docs.getdbt.com/)
- [Snowflake Documentation](https://docs.snowflake.com/)
- [Terraform AWS Provider](https://registry.terraform.io/providers/hashicorp/aws/latest/docs)
- [Airflow Documentation](https://airflow.apache.org/docs/)
- [AWS CLI Reference](https://docs.aws.amazon.com/cli/)

## Next Steps

1. Complete all prerequisites
2. Clone the repository
3. Follow the STEP_BY_STEP_GUIDE.md to set up your environment
4. Run your first dbt model
5. Submit a simple change as a PR
6. Join the team Slack channels
7. Attend data platform team syncs (Tuesdays 10 AM PT)

Welcome to the team! We're excited to have you contributing to the Cal-ITP data platform.
