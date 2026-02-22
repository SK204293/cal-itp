"""
dbt Incremental Realtime DAG

Lightweight DAG that runs dbt incrementally every 15 minutes for realtime-tagged
models. Processes only Snowflake Stream deltas for fast updates.

Dependencies: dbt-core, dbt-snowflake
"""

from datetime import datetime, timedelta
from airflow import DAG
from airflow.operators.ecs import ECSOperator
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
    "retry_delay": timedelta(minutes=2),
}

dag = DAG(
    dag_id="dbt_incremental_rt",
    default_args=default_args,
    description="Lightweight dbt incremental run for realtime models",
    schedule_interval="*/15 * * * *",  # Every 15 minutes
    catchup=False,
    tags=["dbt", "realtime", "incremental"],
    max_active_runs=1,
    on_failure_callback=on_failure_callback,
)

doc_md = """
# dbt Incremental Realtime DAG

Fast dbt run targeting only realtime-tagged models.

## Approach

- Only rebuilds models with `tag:realtime`
- Uses dbt incremental materialization
- Processes only new/changed data via Snowflake Streams
- Completes in <2 minutes typically

## Models Updated

- GTFS realtime vehicle positions processed tables
- GTFS realtime trip updates processed tables
- Real-time metrics and aggregations

## Optimization

- Incremental models append new data only
- Stream-based change detection
- Parallel execution where possible
- No full table refreshes

## Frequency

- Runs every 15 minutes
- Aligned to Kinesis Firehose flush intervals (3 min)
- Minimal resource consumption (100m CPU, 256MB memory)

## Monitoring

- Logs to CloudWatch
- Metrics pushed to CloudWatch
- Failures trigger SNS alerts
"""

dag.doc_md = doc_md


with dag:

    incremental_run = ECSOperator(
        task_id="dbt_run_incremental",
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
                        {
                            "name": "DBT_COMMAND",
                            "value": "run --select tag:realtime --threads 2",
                        },
                        {"name": "DBT_PROFILE", "value": "calitp_prod"},
                        {"name": "RUN_TYPE", "value": "incremental"},
                    ],
                }
            ]
        },
        awslogs_group="/aws/ecs/calitp-dbt-runner",
        awslogs_stream_prefix="ecs/incremental",
        # Lightweight task definition
        cpu=256,
        memory=512,
    )

    incremental_run
