# Architecture Decision Records (ADRs)

This document captures key architectural decisions and their rationale.

## ADR-001: Why Snowflake over Redshift

**Status**: Accepted | **Date**: 2024-01-15

### Context

We needed to choose between AWS Redshift and Snowflake as our data warehouse. Both are mature solutions with different trade-offs.

### Decision

We chose **Snowflake** as our primary data warehouse.

### Rationale

**Advantages of Snowflake**:
- **Separation of compute and storage**: Pay only for what you use. Scale compute independently from storage.
- **Automatic scaling**: Handles concurrency natively without configuration complexity.
- **Superior data sharing**: Snowflake's native data sharing enables real-time collaboration without copying data.
- **Multi-cloud capability**: Can deploy on AWS, Azure, or GCP (future flexibility).
- **Snowpipe**: Automatic file ingestion from cloud storage without manual orchestration.
- **Time-travel and cloning**: Easy data recovery and environment cloning for testing.
- **RBAC and network isolation**: Fine-grained access control and VPC support.
- **dbt integration**: Native support through dbt-snowflake with excellent documentation.
- **Faster deployment**: Minimal infrastructure setup required.

**Redshift Tradeoffs We Avoided**:
- Dense compute clusters require upfront capacity planning
- RA3 nodes (compute-storage separation) add complexity
- Manual Redshift Spectrum setup for external data
- Less mature auto-scaling capabilities
- Slower query compilation on complex queries
- More infrastructure overhead

### Consequences

- **Cost**: Snowflake's pricing is higher per-GB, but separation of compute/storage allows optimization.
- **Lock-in**: Snowflake SQL dialect (though compatible with standard SQL). Migration would require rewriting queries.
- **Vendor management**: Single cloud data warehouse vendor (mitigated by multi-cloud support).

### Related Decisions

- ADR-005: Why Kinesis over Kafka (complementary streaming choice)

---

## ADR-002: Parquet as Standard File Format

**Status**: Accepted | **Date**: 2024-01-15

### Context

External data from GTFS feeds, APIs, and other sources must be staged in S3 before loading into Snowflake. We needed to choose the standard serialization format.

### Decision

We chose **Apache Parquet** as the standard format for all staged data.

### Rationale

**Advantages of Parquet**:
- **Columnar storage**: Query only the columns you need (huge performance improvement).
- **Compression**: SNAPPY compression reduces storage by 70-90% for typical datasets.
- **Schema**: Contains schema information, enabling schema-on-read patterns.
- **Predicate pushdown**: Snowflake can skip entire row groups based on predicates.
- **Splittable**: Can be read in parallel across cluster.
- **Wide ecosystem**: Supported by Pandas, Spark, Snowflake, Arrow, DuckDB, etc.
- **Standards-based**: Apache project, not vendor-specific.

**Alternatives Considered**:
- **CSV**: Human-readable but slow and large. No type information.
- **JSON**: Flexible but slower than Parquet, larger, schema-on-read complexity.
- **Avro**: Similar to Parquet but less mature ecosystem, less predicate pushdown.
- **ORC**: Excellent compression but primarily Hadoop ecosystem.

### Implementation

- All ETL processes produce Parquet output
- Use SNAPPY compression by default
- Include partition columns in S3 path (date, feed_key, etc.)
- Store schema with data for validation

### Consequences

- **Storage cost**: Reduced by ~80% due to compression
- **Query performance**: Dramatically improved (10x+ faster than CSV)
- **Development**: Requires Pandas/Arrow libraries in ETL processes

---

## ADR-003: MWAA over Self-Managed Airflow

**Status**: Accepted | **Date**: 2024-01-15

### Context

We needed an orchestration platform for scheduling and monitoring data pipelines. Options included managed AWS MWAA vs. self-managed Airflow on ECS/EC2.

### Decision

We chose **AWS MWAA (Managed Workflows for Apache Airflow)**.

### Rationale

**Advantages of MWAA**:
- **Fully managed**: No infrastructure maintenance, patching, or scaling decisions.
- **VPC integration**: DAGs run in your VPC with private networking.
- **Secure by default**: IAM authentication, encryption at rest, encrypted logs.
- **Monitoring**: Native CloudWatch integration, automated scaling.
- **Cost**: Pay-per-task-hour, no idle compute charges.
- **Easier upgrades**: Automatic Airflow version upgrades with zero downtime.
- **Plugins and executors**: Full Airflow extensibility preserved.

**Self-Managed Tradeoffs We Avoided**:
- Infrastructure setup and maintenance burden
- HA/DR complexity (multiple nodes, RDS for metadata)
- Manual scaling and patching
- Operational overhead on small team
- SSH/security access management

### Implementation Details

- **Environment size**: Start with medium (1.5 AU), scale up as needed
- **DAG folder**: S3 location with auto-sync
- **Requirements**: Pinned dependency versions in requirements.txt
- **Logging**: CloudWatch logs with 30-day retention
- **Scaling**: Auto-scale workers based on task load

### Consequences

- **Cost**: $0.29/hour environment + $1.26 per scheduler capacity unit
- **Lock-in**: AWS proprietary service (though portable Airflow DAGs)
- **Customization**: Some Airflow plugins may have limitations

### Alternative Considered

- Kubernetes (EKS) with Airflow Helm chart would provide more control but require DevOps expertise

---

## ADR-004: ECS Fargate over Lambda for ETL

**Status**: Accepted | **Date**: 2024-01-15

### Context

We need to run containerized ETL tasks (GTFS downloader, payment extractor, etc.). Options included AWS Lambda vs. ECS Fargate vs. EC2.

### Decision

We chose **ECS Fargate** for long-running ETL tasks.

### Rationale

**Why Fargate over Lambda**:
- **Duration**: Lambda has 15-minute timeout; GTFS downloads can take 20+ minutes
- **Memory**: Fargate supports up to 30GB RAM; Lambda limited to 10GB
- **Logging**: Full Docker container logs in CloudWatch
- **Flexibility**: Can run any Docker image, use any Python library
- **Cost**: For >15 minute tasks, Fargate becomes cheaper
- **Simplicity**: Standard Docker containers, no Lambda layer complexity

**Why Fargate over EC2**:
- **Serverless**: No instance management or patching
- **Cost**: Pay only for task running time
- **Scaling**: Automatic scaling based on CloudWatch metrics
- **Simpler**: No SSH keys or security group management

### Implementation

- **Launch type**: FARGATE (vs EC2)
- **Network mode**: awsvpc (required for Fargate)
- **Task CPU/memory**: Right-sized for each workload
  - GTFS Downloader: 512 CPU, 1024 MB
  - dbt Runner: 1024 CPU, 2048 MB
  - Payments ETL: 512 CPU, 1024 MB
- **Pricing model**: On-demand (no Savings Plans needed for batch workloads)

### Consequences

- **Cost**: Higher per-vCPU than EC2 but no idle compute
- **Debugging**: Must use CloudWatch logs (no SSH)
- **Customization**: Limited to Fargate supported configurations

---

## ADR-005: Kinesis over Kafka for Real-Time Streaming

**Status**: Accepted | **Date**: 2024-01-15

### Context

GTFS real-time feeds (vehicle positions, trip updates) require continuous ingestion. We needed streaming infrastructure for this.

### Decision

We chose **Amazon Kinesis Data Streams** for real-time feed ingestion.

### Rationale

**Advantages of Kinesis**:
- **Fully managed**: No cluster management or operational overhead
- **Scale automatically**: Handle varying data volumes without manual configuration
- **Snowflake integration**: Native Snowflake connector for direct loading
- **Low latency**: Sub-second ingestion into Snowflake
- **Cost**: Pay per shard (predictable), no idle cluster costs
- **Retention**: Flexible retention (24 hours to 365 days)
- **Monitoring**: Native CloudWatch metrics

**Kafka Tradeoffs We Avoided**:
- Requires running Kafka cluster (EC2, ECS, or MSK)
- Operational complexity (monitoring, scaling, upgrades)
- Higher cost (EC2 compute always running)
- DevOps knowledge required
- More suitable for very high volume (>100k messages/sec)

### Implementation

- **Shard count**: Start with 1 shard (1000 PUT records/sec capacity)
- **Retention**: 24 hours (sufficient for daily reconciliation)
- **Partition key**: feed_key (ensures same feed stays on same shard)
- **Consumer**: Snowflake Snowpipe for direct ingestion

### Data Volume Estimate

- ~1000 vehicles updating every 20 seconds = 50 messages/sec
- Trip updates: ~100 messages/sec
- Alerts: ~10 messages/sec
- **Total**: ~160 messages/sec < 1000 messages/sec capacity

### Consequences

- **Lock-in**: AWS proprietary (portable data, not portable infrastructure)
- **Learning curve**: Different mental model than Kafka
- **Cost**: More expensive than self-managed Kafka at high volumes (>1000 msgs/sec)

---

## ADR-006: GitHub Actions for CI/CD

**Status**: Accepted | **Date**: 2024-02-01

### Context

We need a CI/CD platform for testing and deploying code changes across infrastructure (Terraform), data models (dbt), and applications (Docker).

### Decision

We chose **GitHub Actions** as our primary CI/CD platform.

### Rationale

**Advantages**:
- **Cost**: Free for public repos, generous free tier for private repos (2000 minutes/month)
- **Native integration**: Built into GitHub (no separate service to manage)
- **Ecosystem**: Large marketplace of pre-built actions
- **Security**: Repository secrets management, OIDC role assumption
- **Flexibility**: Can run any command in Docker or standard runners
- **Parallelization**: Matrix builds for testing multiple environments

**Workflows Implemented**:
- **dbt CI**: Compile, test, and validate on PR
- **dbt Deploy**: Full refresh on staging, incremental on prod
- **Terraform CI**: Format check, validate, plan
- **Terraform Deploy**: Apply across dev → staging → prod
- **Container Build**: Build and push Docker images on main branch

### Implementation Details

- **Runners**: GitHub-hosted Ubuntu runners (sufficient for our workloads)
- **Secrets**: AWS credentials, Snowflake credentials via GitHub Secrets
- **OIDC**: AWS federation for temporary credential assumption
- **Notifications**: Slack integration for deployment status

### Consequences

- **Vendor lock-in**: GitHub Actions (though portable workflows)
- **Scaling**: 20 concurrent jobs limit (sufficient for current volume)
- **Cost**: Free tier should cover current usage (<2000 minutes/month)

---

## ADR-007: dbt for Transformation

**Status**: Accepted | **Date**: 2024-01-15

### Context

Data transformation logic (cleaning, aggregation, joining, business logic) must be version controlled, tested, and documented.

### Decision

We chose **dbt (Data Build Tool)** as our transformation framework.

### Rationale

**Advantages of dbt**:
- **Version control**: SQL models in Git with full history
- **Testing**: Built-in testing framework for data quality
- **Documentation**: Auto-generates documentation from YAML and SQL comments
- **Modularity**: Reusable macros and tests across projects
- **DAG management**: Automatically determines execution order
- **Snowflake native**: Best-in-class Snowflake integration
- **Debugging**: Easy to inspect intermediate results
- **Team collaboration**: Code reviews for data changes

**Alternatives Considered**:
- **Stored Procedures**: Less testable, harder to version control
- **Spark/PySpark**: Overly complex for structured data operations
- **Dataflow**: Google Cloud specific, less mature ecosystem
- **Matillion/Talend**: Visual ETL tools with less code control

### Project Structure

```
dbt/
├── models/
│   ├── staging/      # Raw → consistent format
│   ├── intermediate/ # Intermediate calculations
│   └── marts/        # Final analytics tables
├── tests/            # Data quality tests
├── macros/           # Reusable SQL functions
├── seeds/            # Static reference data
└── dbt_project.yml   # Configuration
```

### Consequences

- **Learning curve**: SQL + Jinja2 templating
- **Performance**: Depends on Snowflake warehouse resources
- **Limited Python**: dbt-python (v1.8+) for custom transforms, but SQL-first approach

---

## ADR-008: Infrastructure as Code with Terraform

**Status**: Accepted | **Date**: 2024-01-15

### Context

AWS infrastructure (VPC, ECS, RDS, IAM, etc.) must be reproducible, version controlled, and environment-aware.

### Decision

We chose **Terraform** with HCL language for infrastructure as code.

### Rationale

**Advantages of Terraform**:
- **Declarative**: Describe desired state, Terraform handles implementation
- **Provider agnostic**: Same code works across AWS, Azure, GCP (multi-cloud ready)
- **State management**: Remote state with DynamoDB locking
- **Modularity**: Reusable modules for common patterns
- **Ecosystem**: Large number of community modules
- **Plan-apply**: Review changes before applying

**Alternatives Considered**:
- **CloudFormation**: AWS-only, more verbose, less community support
- **Pulumi**: Code-based (Python/Go/TypeScript), newer, smaller ecosystem
- **CDK**: AWS-only, abstraction over CloudFormation

### Project Structure

```
terraform/
├── main.tf          # Provider and resource definitions
├── variables.tf     # Input variable definitions
├── outputs.tf       # Output definitions
├── environments/    # Environment-specific variables
│   ├── dev.tfvars
│   ├── staging.tfvars
│   └── prod.tfvars
└── modules/         # Reusable modules
```

### Consequences

- **Learning curve**: HCL syntax and Terraform concepts
- **State management**: Must secure and backup tfstate files
- **Team coordination**: Remote state prevents concurrent applies

---

## Summary of Key Decisions

| Decision | Choice | Rationale |
|----------|--------|-----------|
| Data Warehouse | Snowflake | Separation of compute/storage, native Snowpipe, dbt integration |
| File Format | Parquet | Columnar, compressed, schema, high query performance |
| Orchestration | MWAA | Fully managed, VPC-native, Airflow compatibility |
| ETL Compute | ECS Fargate | Serverless, flexible, cost-effective for batch jobs |
| Real-time Streaming | Kinesis | Fully managed, auto-scaling, Snowflake integration |
| CI/CD | GitHub Actions | Free, native to GitHub, flexible, good ecosystem |
| Transformation | dbt | Version control, testing, documentation, Snowflake native |
| Infrastructure | Terraform | Declarative, multi-cloud ready, mature ecosystem |

## Future Considerations

- **Multi-region**: Terraform modules support regional replication
- **Disaster recovery**: Snowflake backup and recovery procedures
- **Cost optimization**: Reserved capacity vs. on-demand analysis
- **Performance tuning**: Query optimization and warehouse sizing
- **Compliance**: Encryption, audit logging, data residency requirements

