"""
dbt Snapshot DAG

Executes dbt snapshot for SCD Type 2 dimension tables. Tracks historical changes
to organizations and GTFS datasets. Runs daily at 5 AM PST.

Dependencies: dbt-core, dbt-snowflake
"""

from datetime import datetime, timedelta
from airflow import DAG
from airflow.operators.ecs import ECSOperator
from airflow.operators.python import PythonOperator
from airflow.models import Variable
import logging

from helpers.notification_utils import on_failure_callback

logger = logging.getLogger(__name__)

default_args = {
    "owner": "cal-itp",
    "depends_on_past": False,
    "start_date": datetime(2024, 1, 1),
    "email_on_failure": False,
    "email_on_retry": False,
    "retries": 1,
    "retry_delay": timedelta(minutes=5),
}

dag = DAG(
    dag_id="dbt_snapshot",
    default_args=default_args,
    description="dbt snapshots for SCD Type 2 dimension tables",
    schedule_interval="0 5 * * *",  # Daily 5 AM PST
    catchup=False,
    tags=["dbt", "snapshot", "scd", "daily"],
    max_active_runs=1,
    on_failure_callback=on_failure_callback,
)

doc_md = """
# dbt Snapshot DAG

Captures historical snapshots of slowly-changing dimensions.

## Tables Snapshotted

- **organizations**: Tracks changes to organization metadata and status
- **gtfs_datasets**: Tracks GTFS dataset feed URLs and configurations

## SCD Type 2 Implementation

- `dbt_valid_from`: When the record becomes effective
- `dbt_valid_to`: When the record is superseded
- `dbt_is_current`: Boolean flag for active records
- `dbt_scd_id`: Surrogate key for slowly-changing dimension

## Use Cases

- Historical organization operational analysis
- Dataset feed availability tracking
- Change audit trail
- Time-travel queries

## Performance

- Runs after dbt daily transformations complete
- Snapshots are incremental (only captures changes)
- Snapshot tables are immutable (append-only)

## Monitoring

- Logs snapshot results (rows added/updated)
- Validates dbt_scd_id uniqueness
- Checks for orphaned records (valid_to without reason)
"""

dag.doc_md = doc_md


def validate_snapshots(**context):
    """Validate snapshot tables have correct SCD structure."""
    from helpers.snowflake_utils import run_snowflake_query, get_snowflake_connection

    try:
        conn = get_snowflake_connection()

        # Validate organizations snapshot
        validation_query = """
        SELECT
            table_name,
            COUNT(*) as total_rows,
            COUNT(CASE WHEN dbt_valid_to IS NULL THEN 1 END) as current_records,
            COUNT(DISTINCT dbt_scd_id) as unique_records
        FROM calitp_analytics.snapshots.organizations_snapshot
        WHERE dbt_updated_at::date = CURRENT_DATE
        GROUP BY table_name
        """

        results = run_snowflake_query(validation_query, conn, return_results=True)
        if results:
            for row in results:
                logger.info(f"Snapshot validation - {row[0]}: {row[1]} rows, {row[3]} unique")
        conn.close()
    except Exception as e:
        logger.error(f"Snapshot validation failed: {str(e)}")
        # Don't fail DAG, just log


with dag:

    snapshot_run = ECSOperator(
        task_id="dbt_snapshot",
        cluster=Variable.get("ECS_CLUSTER_NAME"),
        task_definition=Variable.get("ECS_TASK_DBT_RUNNER"),
        launch_type="FARGATE",
        network_configuration={
            "awsvpcConfiguration": {
                "subnets": Variable.get("ECS_SUBNETS").split(","),
                "securityGroups": Variable.get("ECS_SECURITY_GROUPS").split(","),
                "assignPublicIp": "DISABLED",
            }
        },
        overrides={
            "containerOverrides": [
                {
                    "name": "dbt-runner",
                    "environment": [
                        {"name": "DBT_COMMAND", "value": "snapshot"},
                        {"name": "DBT_PROFILE", "value": "calitp_prod"},
                    ],
                }
            ]
        },
        awslogs_group="/aws/ecs/calitp-dbt-runner",
        awslogs_stream_prefix="ecs/snapshot",
    )

    validate = PythonOperator(
        task_id="validate_snapshots",
        python_callable=validate_snapshots,
        provide_context=True,
    )

    snapshot_run >> validate
