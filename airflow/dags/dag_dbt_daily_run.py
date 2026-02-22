"""
dbt Daily Run DAG

Orchestrates the complete dbt workflow: freshness checks, staging, intermediate,
marts, tests, and documentation. Runs daily at 4 AM PST after ingestion DAGs.

Dependencies: dbt-core, dbt-snowflake
"""

from datetime import datetime, timedelta
from airflow import DAG
from airflow.operators.ecs import ECSOperator
from airflow.sensors.external_task import ExternalTaskSensor
from airflow.operators.python import PythonOperator
from airflow.models import Variable
import logging

from helpers.notification_utils import on_failure_callback, send_slack_notification

logger = logging.getLogger(__name__)

default_args = {
    "owner": "cal-itp",
    "depends_on_past": False,
    "start_date": datetime(2024, 1, 1),
    "email_on_failure": False,
    "email_on_retry": False,
    "retries": 1,
    "retry_delay": timedelta(minutes=10),
}

dag = DAG(
    dag_id="dbt_daily_run",
    default_args=default_args,
    description="Daily dbt transformations and tests",
    schedule_interval="0 4 * * *",  # Daily 4 AM PST
    catchup=False,
    tags=["dbt", "transformation", "daily"],
    max_active_runs=1,
    on_failure_callback=on_failure_callback,
)

doc_md = """
# dbt Daily Run DAG

Orchestrates complete dbt transformation pipeline.

## Stages

1. **dbt_source_freshness**: Check freshness of all data sources
2. **dbt_run_staging**: Build staging layer (minimal transformations)
3. **dbt_run_intermediate**: Build intermediate layer (business logic)
4. **dbt_run_marts**: Build mart layer (analytics-ready tables)
5. **dbt_test**: Run comprehensive test suite
6. **dbt_generate_docs**: Generate updated documentation

## Upstream Dependencies

- gtfs_schedule_download: GTFS schedule data
- airtable_sync: Airtable reference data
- payments_etl: Littlepay payment data

## dbt Packages

- dbt-utils: Utility macros
- dbt-expectations: Data quality assertions
- dbt-audit-helper: Change data logging

## Performance

- Staging builds in parallel (fast)
- Intermediate sequential (dependencies)
- Marts builds in parallel
- Tests run on all models
- Docs generation (~2 min)

## Failure Handling

- Source freshness warnings don't fail DAG
- Test failures are reported but DAG completes
- Alerts sent to Slack with test details
"""

dag.doc_md = doc_md


def on_dbt_success(context):
    """Send success notification with dbt run summary."""
    try:
        dag_run = context["dag_run"]
        duration = (context["end_date"] - context["start_date"]).total_seconds()

        blocks = [
            {
                "type": "header",
                "text": {
                    "type": "plain_text",
                    "text": "dbt Daily Run Completed Successfully",
                },
            },
            {
                "type": "section",
                "fields": [
                    {
                        "type": "mrkdwn",
                        "text": f"*Execution Date:*\n{context['execution_date']}",
                    },
                    {
                        "type": "mrkdwn",
                        "text": f"*Duration:*\n{duration:.0f}s",
                    },
                ],
            },
            {
                "type": "section",
                "text": {
                    "type": "mrkdwn",
                    "text": "_All staging, intermediate, and mart models built and tested._",
                },
            },
        ]
        send_slack_notification(message="", webhook_url=Variable.get("SLACK_WEBHOOK_URL"))
    except Exception as e:
        logger.error(f"Failed to send success notification: {str(e)}")


with dag:

    # Wait for upstream ingestion DAGs
    wait_gtfs = ExternalTaskSensor(
        task_id="wait_gtfs_schedule_download",
        external_dag_id="gtfs_schedule_download",
        external_task_id="verify_snowpipe",
        timeout=3600,  # 1 hour max wait
        mode="reschedule",
        poke_interval=60,
    )

    wait_airtable = ExternalTaskSensor(
        task_id="wait_airtable_sync",
        external_dag_id="airtable_sync",
        external_task_id="summary",
        timeout=3600,
        mode="reschedule",
        poke_interval=60,
    )

    # dbt source freshness check
    freshness_check = ECSOperator(
        task_id="dbt_source_freshness",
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
                        {"name": "DBT_COMMAND", "value": "source freshness"},
                        {"name": "DBT_PROFILE", "value": "calitp_prod"},
                        {"name": "RUN_DATE", "value": "{{ ds }}"},
                    ],
                }
            ]
        },
        awslogs_group="/aws/ecs/calitp-dbt-runner",
        awslogs_stream_prefix="ecs/freshness",
    )

    # dbt staging models
    staging = ECSOperator(
        task_id="dbt_run_staging",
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
                        {"name": "DBT_COMMAND", "value": "run --select tag:staging"},
                        {"name": "DBT_PROFILE", "value": "calitp_prod"},
                    ],
                }
            ]
        },
        awslogs_group="/aws/ecs/calitp-dbt-runner",
        awslogs_stream_prefix="ecs/staging",
    )

    # dbt intermediate models
    intermediate = ECSOperator(
        task_id="dbt_run_intermediate",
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
                            "value": "run --select tag:intermediate",
                        },
                        {"name": "DBT_PROFILE", "value": "calitp_prod"},
                    ],
                }
            ]
        },
        awslogs_group="/aws/ecs/calitp-dbt-runner",
        awslogs_stream_prefix="ecs/intermediate",
    )

    # dbt marts
    marts = ECSOperator(
        task_id="dbt_run_marts",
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
                        {"name": "DBT_COMMAND", "value": "run --select tag:mart"},
                        {"name": "DBT_PROFILE", "value": "calitp_prod"},
                    ],
                }
            ]
        },
        awslogs_group="/aws/ecs/calitp-dbt-runner",
        awslogs_stream_prefix="ecs/marts",
    )

    # dbt tests
    tests = ECSOperator(
        task_id="dbt_test",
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
                        {"name": "DBT_COMMAND", "value": "test"},
                        {"name": "DBT_PROFILE", "value": "calitp_prod"},
                    ],
                }
            ]
        },
        awslogs_group="/aws/ecs/calitp-dbt-runner",
        awslogs_stream_prefix="ecs/tests",
        trigger_rule="all_done",  # Run even if prior tasks fail
    )

    # Generate docs
    docs = ECSOperator(
        task_id="dbt_generate_docs",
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
                        {"name": "DBT_COMMAND", "value": "docs generate"},
                        {"name": "DBT_PROFILE", "value": "calitp_prod"},
                    ],
                }
            ]
        },
        awslogs_group="/aws/ecs/calitp-dbt-runner",
        awslogs_stream_prefix="ecs/docs",
    )

    # Success notification
    success = PythonOperator(
        task_id="notify_success",
        python_callable=on_dbt_success,
        provide_context=True,
        trigger_rule="all_success",
    )

    # Task dependencies
    [wait_gtfs, wait_airtable] >> freshness_check >> staging >> intermediate >> marts >> tests >> docs >> success
