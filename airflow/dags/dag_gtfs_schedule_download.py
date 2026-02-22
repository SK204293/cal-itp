"""
GTFS Schedule Download DAG

Downloads GTFS schedule data from active transit agencies, converts to Parquet,
and uploads to S3 for Snowpipe ingestion. Runs daily at 2 AM PST.

Dependencies: boto3, pandas, requests, pyarrow
"""

from datetime import datetime, timedelta
from airflow import DAG
from airflow.operators.python import PythonOperator
from airflow.operators.ecs import ECSOperator
from airflow.models import Variable
from airflow.utils.task_group import TaskGroup
import logging

from helpers.notification_utils import on_failure_callback, send_sns_alert
from helpers.s3_utils import cleanup_old_s3_files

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
    dag_id="gtfs_schedule_download",
    default_args=default_args,
    description="Download GTFS schedule data and upload to S3",
    schedule_interval="0 2 * * *",  # Daily 2 AM PST
    catchup=False,
    tags=["gtfs", "schedule", "ingestion", "daily"],
    max_active_runs=1,
    on_failure_callback=on_failure_callback,
)

doc_md = """
# GTFS Schedule Download DAG

Downloads current GTFS schedule data from all active transit agencies.

## Process Flow

1. **fetch_active_feeds**: Query Airtable for agencies with active GTFS feeds
2. **download_all_feeds**: ECS task downloads ZIP files from agency URLs
3. **convert_to_parquet**: Transform CSVs to Parquet format
4. **upload_to_s3**: Upload to calitp-data-raw/gtfs/schedules/ partition
5. **cleanup_old_files**: Remove files older than 30 days
6. **verify_snowpipe**: Check Snowflake table load completion

## Downstream Dependencies

- dbt_daily_run (depends on completion)
- analytics queries expect fresh data by 6 AM

## Monitoring

- SNS alerts on failure
- Logs in CloudWatch: /aws/mwaa/calitp/gtfs-schedule-download
- Metrics: download count, total size, duration
"""

dag.doc_md = doc_md


def fetch_active_feeds(**context):
    """
    Fetch list of active GTFS feeds from Airtable.

    Returns: List of feed URLs and metadata
    """
    import requests

    try:
        airtable_key = Variable.get("AIRTABLE_API_KEY")
        airtable_base = Variable.get("AIRTABLE_BASE_ID")

        url = f"https://api.airtable.com/v0/{airtable_base}/Feeds"
        headers = {"Authorization": f"Bearer {airtable_key}"}
        params = {
            "filterByFormula": "{gtfs_schedule_url} != BLANK()",
            "maxRecords": 100,
        }

        response = requests.get(url, headers=headers, params=params, timeout=30)
        response.raise_for_status()

        records = response.json().get("records", [])
        active_feeds = [
            {
                "id": r["id"],
                "name": r["fields"].get("name"),
                "url": r["fields"].get("gtfs_schedule_url"),
            }
            for r in records
            if r["fields"].get("gtfs_schedule_url")
        ]

        logger.info(f"Found {len(active_feeds)} active GTFS feeds")
        context["task_instance"].xcom_push(key="active_feeds", value=active_feeds)
        return len(active_feeds)
    except Exception as e:
        logger.error(f"Failed to fetch active feeds: {str(e)}")
        raise


def cleanup_old_schedule_files(**context):
    """Remove GTFS schedule files older than 30 days."""
    try:
        bucket = Variable.get("CALITP_DATA_BUCKET")
        cleanup_old_s3_files(
            bucket=bucket,
            prefix="gtfs/schedules/",
            days_retention=30,
            dry_run=False,
        )
        logger.info("Cleanup of old GTFS files completed")
    except Exception as e:
        logger.error(f"Failed to cleanup old files: {str(e)}")
        raise


def verify_snowpipe_load(**context):
    """Verify that Snowpipe has loaded data into calitp_raw.raw.gtfs_schedules."""
    from helpers.snowflake_utils import get_snowflake_connection, run_snowflake_query

    try:
        conn = get_snowflake_connection()
        query = """
        SELECT COUNT(*) as record_count
        FROM SNOWFLAKE.ACCOUNT_USAGE.LOAD_HISTORY
        WHERE TABLE_NAME = 'GTFS_SCHEDULES'
            AND SCHEMA_NAME = 'RAW'
            AND CREATED_ON >= CURRENT_TIMESTAMP - INTERVAL '2 hours'
        """
        results = run_snowflake_query(query, conn, return_results=True)
        if results and results[0][0] > 0:
            logger.info(f"Snowpipe load verified: {results[0][0]} files processed")
        else:
            logger.warning("No recent Snowpipe loads detected")
    except Exception as e:
        logger.error(f"Failed to verify Snowpipe load: {str(e)}")
        # Don't fail DAG, just log warning


with dag:

    fetch_feeds = PythonOperator(
        task_id="fetch_active_feeds",
        python_callable=fetch_active_feeds,
        provide_context=True,
    )

    download_feeds = ECSOperator(
        task_id="download_all_feeds",
        cluster=Variable.get("ECS_CLUSTER_NAME"),
        task_definition=Variable.get("ECS_TASK_GTFS_DOWNLOADER"),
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
                    "name": "gtfs-downloader",
                    "environment": [
                        {"name": "FEEDS_DATE", "value": "{{ ds }}"},
                        {"name": "S3_BUCKET", "value": Variable.get("CALITP_DATA_BUCKET")},
                    ],
                }
            ]
        },
        awslogs_group="/aws/ecs/calitp-gtfs-downloader",
        awslogs_stream_prefix="ecs",
    )

    convert_parquet = ECSOperator(
        task_id="convert_to_parquet",
        cluster=Variable.get("ECS_CLUSTER_NAME"),
        task_definition=Variable.get("ECS_TASK_GTFS_CONVERTER"),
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
                    "name": "gtfs-converter",
                    "environment": [
                        {"name": "PROCESS_DATE", "value": "{{ ds }}"},
                        {"name": "S3_BUCKET", "value": Variable.get("CALITP_DATA_BUCKET")},
                    ],
                }
            ]
        },
        awslogs_group="/aws/ecs/calitp-gtfs-converter",
        awslogs_stream_prefix="ecs",
    )

    upload_s3 = ECSOperator(
        task_id="upload_to_s3",
        cluster=Variable.get("ECS_CLUSTER_NAME"),
        task_definition=Variable.get("ECS_TASK_S3_UPLOADER"),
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
                    "name": "s3-uploader",
                    "environment": [
                        {"name": "DATA_DATE", "value": "{{ ds }}"},
                        {"name": "S3_BUCKET", "value": Variable.get("CALITP_DATA_BUCKET")},
                        {"name": "S3_PREFIX", "value": "gtfs/schedules/"},
                    ],
                }
            ]
        },
        awslogs_group="/aws/ecs/calitp-s3-uploader",
        awslogs_stream_prefix="ecs",
    )

    cleanup_files = PythonOperator(
        task_id="cleanup_old_files",
        python_callable=cleanup_old_schedule_files,
    )

    verify_load = PythonOperator(
        task_id="verify_snowpipe",
        python_callable=verify_snowpipe_load,
    )

    # Task dependencies
    fetch_feeds >> download_feeds >> convert_parquet >> upload_s3 >> cleanup_files >> verify_load
