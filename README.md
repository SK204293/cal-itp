# Cal-ITP Data Platform - Snowflake Edition

A modern, cloud-native data infrastructure for California public transit agencies built on AWS, Snowflake, and dbt.

[![dbt CI](https://github.com/cal-itp/data-infra/actions/workflows/dbt_ci.yml/badge.svg)](https://github.com/cal-itp/data-infra/actions/workflows/dbt_ci.yml)
[![Terraform CI](https://github.com/cal-itp/data-infra/actions/workflows/terraform_ci.yml/badge.svg)](https://github.com/cal-itp/data-infra/actions/workflows/terraform_ci.yml)
[![Container Build](https://github.com/cal-itp/data-infra/actions/workflows/container_build.yml/badge.svg)](https://github.com/cal-itp/data-infra/actions/workflows/container_build.yml)

## Project Overview

The Cal-ITP data platform ingests, transforms, and serves data from multiple transit agencies including:

- **GTFS Schedule Data**: Stop locations, routes, trips, schedules
- **GTFS Real-Time Data**: Vehicle positions, trip updates, service alerts
- **Payment Data**: Fare transactions from Littlepay
- **Reference Data**: Agency metadata, stop information, calendar events

The platform automatically processes this data through:

1. **Ingestion**: ECS containers download/extract data and upload to S3
2. **Raw Layer**: Snowpipe auto-loads files into Snowflake
3. **Transformation**: dbt models clean and enrich data
4. **Analytics**: Snowflake tables power BI tools and reports
5. **Real-time**: Kinesis streams handle continuous data feeds

## Quick Start

### Prerequisites

- Python 3.11+
- Docker Desktop
- AWS CLI v2
- SnowSQL CLI
- Terraform v1.5+

See [ONBOARDING.md](docs/ONBOARDING.md) for detailed setup instructions.

### Get Running in 5 Minutes

```bash
# 1. Clone repository
git clone https://github.com/cal-itp/data-infra.git
cd data-infra/calitp-snowflake

# 2. Configure credentials
export AWS_PROFILE=calitp
export SNOWFLAKE_ACCOUNT=your_account
export SNOWFLAKE_USER=your_username
export SNOWFLAKE_PASSWORD=your_password

# 3. Test connections
aws sts get-caller-identity
snowsql -a $SNOWFLAKE_ACCOUNT -u $SNOWFLAKE_USER -w COMPUTE_WH

# 4. Run first dbt model
cd dbt
dbt run --select stg_stops
dbt test --select stg_stops
```

## Directory Structure

```
calitp-snowflake/
├── ecs/
│   ├── containers/              # Docker images for ETL
│   │   ├── gtfs-downloader/     # GTFS schedule download
│   │   ├── airtable-extractor/  # Reference data extraction
│   │   ├── dbt-runner/          # dbt orchestration
│   │   ├── gtfs-rt-producer/    # Real-time feed consumer
│   │   └── payments-etl/        # Payment data extraction
│   └── task-definitions/        # ECS task definitions
├── terraform/                   # Infrastructure as Code
│   ├── main.tf
│   ├── variables.tf
│   ├── outputs.tf
│   └── environments/            # Environment configs
├── dbt/                         # Data transformation models
│   ├── models/
│   │   ├── staging/
│   │   ├── intermediate/
│   │   └── marts/
│   ├── tests/
│   ├── macros/
│   └── dbt_project.yml
├── airflow/                     # MWAA DAG definitions
│   ├── dags/
│   ├── plugins/
│   └── requirements.txt
├── scripts/
│   ├── setup/                   # Bootstrap scripts
│   │   ├── 01_bootstrap_aws.sh
│   │   ├── 02_deploy_snowflake.sh
│   │   ├── 03_deploy_terraform.sh
│   │   ├── 04_deploy_dbt.sh
│   │   ├── 05_deploy_airflow.sh
│   │   └── 06_build_containers.sh
│   ├── migration/               # BigQuery → Snowflake
│   └── validation/              # Data quality checks
├── .github/workflows/           # CI/CD pipelines
│   ├── dbt_ci.yml
│   ├── dbt_deploy.yml
│   ├── terraform_ci.yml
│   ├── terraform_deploy.yml
│   └── container_build.yml
├── docs/                        # Documentation
│   ├── ONBOARDING.md            # Getting started guide
│   ├── STEP_BY_STEP_GUIDE.md    # Build and run guide
│   ├── ARCHITECTURE_DECISIONS.md
│   └── README.md (this file)
└── config/                      # Configuration files
    ├── snowflake_dev.env
    ├── snowflake_staging.env
    └── snowflake_prod.env
```

## Key Features

### Data Ingestion
- **Automated Downloads**: ECS-based GTFS and payment data extraction
- **Real-time Streams**: Kinesis consumers for continuous data feeds
- **Scheduled Tasks**: MWAA orchestration of ETL workflows
- **Error Handling**: Automatic retries and Dead Letter Queues

### Data Warehouse
- **Snowflake**: Managed warehouse with automatic scaling
- **Snowpipe**: Automatic S3 → Snowflake data loading
- **Streams**: Change Data Capture for incremental loads
- **Time-travel**: Full data history and point-in-time recovery

### Data Transformation
- **dbt Models**: Version-controlled SQL transformations
- **Testing**: Automatic data quality tests on every run
- **Documentation**: Self-documenting models with dbt docs
- **Modular**: Staging → Intermediate → Marts pattern

### Monitoring
- **CloudWatch**: Infrastructure metrics and logs
- **Data Quality**: Automated validation checks
- **Slack Alerts**: Real-time notifications of issues
- **Dashboards**: Custom Tableau/Looker visualizations

## Technology Stack

| Component | Technology | Purpose |
|-----------|-----------|---------|
| Cloud Provider | AWS | Infrastructure and storage |
| Data Warehouse | Snowflake | Analytics database |
| Transformation | dbt | SQL-based data modeling |
| Orchestration | MWAA | Airflow workflow scheduling |
| Containers | ECS Fargate | Serverless compute |
| Streaming | Kinesis | Real-time data pipelines |
| IaC | Terraform | Infrastructure management |
| CI/CD | GitHub Actions | Automated testing and deployment |
| Monitoring | CloudWatch | Metrics and logging |

## Common Tasks

### Add a New dbt Model

```bash
cd dbt

# Create model file
cat > models/staging/stg_new_table.sql << 'EOF'
{{ config(materialized='table') }}

select * from {{ source('raw', 'source_table') }}
EOF

# Test it
dbt run --select stg_new_table
dbt test --select stg_new_table

# Document it (add to schema.yml)
```

### Deploy Infrastructure Changes

```bash
cd terraform

# Plan changes
terraform plan -var-file=environments/prod.tfvars -out=prod.tfplan

# Review the plan carefully
terraform show prod.tfplan

# Apply changes
terraform apply prod.tfplan
```

### Run dbt Tests

```bash
cd dbt

# All tests
dbt test

# Specific model
dbt test --select model_name

# Store failures for inspection
dbt test --store-failures
```

### Check Data Freshness

```bash
cd dbt

# Check source freshness
dbt source freshness

# Get email alerts if data is stale
```

### View dbt Documentation

```bash
cd dbt

# Generate docs
dbt docs generate

# View in browser
dbt docs serve
# Visit http://localhost:8000
```

## Development Workflow

1. **Create feature branch**: `git checkout -b feature/description`
2. **Make changes**: Update models, tests, infrastructure
3. **Run tests**: `dbt test`, `terraform validate`
4. **Push branch**: `git push origin feature/description`
5. **Create PR**: CI checks run automatically
6. **Address feedback**: Iterate based on review comments
7. **Merge**: GitHub automatically runs deploy workflows

## CI/CD Pipelines

### dbt CI (Pull Requests)
- Compiles models
- Runs tests
- Checks freshness
- Lints SQL
- Comments PR with results

### dbt Deploy (Main Branch)
- Deploys to staging (full refresh)
- Runs tests on staging
- Deploys to production (incremental)
- Generates and uploads docs

### Terraform CI (Pull Requests)
- Formats check
- Validates configuration
- Plans infrastructure changes
- Security scanning with Checkov
- Comments PR with plan

### Terraform Deploy (Main Branch)
- Applies to dev
- Applies to staging
- Applies to production
- Slack notifications

### Container Build (Main Branch)
- Builds Docker images
- Pushes to ECR
- Updates ECS task definitions

## Monitoring and Alerts

### CloudWatch Dashboards
- ECS task success/failure rates
- S3 file counts
- Snowflake warehouse utilization
- Query execution times

### Snowflake Resource Monitors
- Credit usage tracking
- Automatic warehouse suspension

### Slack Notifications
- Pipeline failures
- Data quality test failures
- Infrastructure changes
- Deployment status

## Documentation

- **[ONBOARDING.md](docs/ONBOARDING.md)**: Getting started (500+ lines)
- **[STEP_BY_STEP_GUIDE.md](docs/STEP_BY_STEP_GUIDE.md)**: Full build guide (500+ lines)
- **[ARCHITECTURE_DECISIONS.md](docs/ARCHITECTURE_DECISIONS.md)**: Design rationale
- **dbt Docs**: `dbt docs serve` (auto-generated)
- **Code Comments**: Extensive inline documentation

## Contributing

1. Read [ONBOARDING.md](docs/ONBOARDING.md)
2. Follow [development workflow](#development-workflow)
3. Write tests for new functionality
4. Document changes in model YAML files
5. Keep ARCHITECTURE_DECISIONS.md updated for major changes

## Troubleshooting

### dbt compilation fails
See [ONBOARDING.md#troubleshooting](docs/ONBOARDING.md#troubleshooting)

### Snowflake connection issues
```bash
snowsql -a $SNOWFLAKE_ACCOUNT -u $SNOWFLAKE_USER -w COMPUTE_WH
SELECT CURRENT_USER(), CURRENT_DATABASE();
```

### ECS tasks failing
```bash
aws logs tail /ecs/calitp-gtfs-downloader --follow
```

### Snowpipe not loading files
```sql
SELECT SYSTEM$PIPE_STATUS('RAW.gtfs_schedule_pipe');
SELECT * FROM TABLE(snowflake.information_schema.copy_history())
ORDER BY LAST_LOAD_TIME DESC;
```

## Team

- **Data Engineering Lead**: [Name] - Infrastructure and architecture
- **Analytics Engineer**: [Name] - dbt models and transformations
- **Data Analyst**: [Name] - Reporting and insights

See [ONBOARDING.md#team-contacts](docs/ONBOARDING.md#team-contacts) for full contact info.

## Support

- **Documentation**: See `/docs` directory
- **Issues**: Open GitHub issue for bugs
- **Questions**: Ask in Slack #data-platform
- **Urgent**: Page on-call engineer

## License

[Your License Here]

## Additional Resources

- [dbt Documentation](https://docs.getdbt.com/)
- [Snowflake Documentation](https://docs.snowflake.com/)
- [Terraform AWS Provider](https://registry.terraform.io/providers/hashicorp/aws/latest/docs)
- [AWS MWAA Documentation](https://docs.aws.amazon.com/mwaa/)
- [Architecture Decisions](docs/ARCHITECTURE_DECISIONS.md)

---

**Last Updated**: 2024-02-21
**Version**: 1.0.0
**Status**: Production Ready

For questions or feedback, contact the Data Engineering team.
