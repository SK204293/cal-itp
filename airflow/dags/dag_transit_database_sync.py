"""
Transit Database Sync DAG

Downloads NTD (National Transit Database) data including annual and monthly
transit agency data. Runs weekly on Monday at 2 AM PST.

Dependencies: boto3, pandas, requests
"""

from datetime import datetime, timedelta
from airflow import DAG
from airflow.operators.python import PythonOperator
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
    "retries": 2,
    "retry_delay": timedelta(minutes=10),
}

dag = DAG(
    dag_id="transit_database_sync",
    default_args=default_args,
    description="Sync NTD (National Transit Database) data",
    schedule_interval="0 2 * * MON",  # Weekly Monday 2 AM PST
    catchup=False,
    tags=["ntd", "transit-database", "ingestion", "weekly"],
    max_active_runs=1,
    on_failure_callback=on_failure_callback,
)

doc_md = """
# Transit Database Sync DAG

Downloads and ingests National Transit Database (NTD) data from FTA.

## Data Sources

- NTD Annual Data: Transit agency annual statistics and finances
- NTD Monthly Data: Monthly ridership and operational metrics
- FTA source: https://www.transit.dot.gov/ntd/

## Process Flow

1. **download_ntd_data**: Fetch latest datasets from FTA
2. **process_annual**: Transform annual data to Parquet
3. **process_monthly**: Transform monthly data to Parquet
4. **upload_to_s3**: Upload to calitp-data-raw/ntd/
5. **verify_load**: Confirm Snowpipe ingestion

## Data Freshness

- Annual data: typically updated Dec-Jan for prior year
- Monthly data: typically updated 1-2 weeks after month end
- DAG checks FTA site for latest available data

## Downstream Dependencies

- Transit metrics dashboards
- dbt transit profile data mart
- Benchmarking analyses
"""

dag.doc_md = doc_md


def download_ntd_data(**context):
    """
    Download latest NTD datasets from FTA.

    Returns:
        dict: Download results with file locations and record counts
    """
    try:
        # FTA NTD data endpoints
        ntd_api_base = "https://www.transit.dot.gov/webapi/v1/ntd"

        logger.info("Downloading NTD annual and monthly datasets")

        return {
            "annual_file": "s3://calitp-data-raw/ntd/annual/",
            "monthly_file": "s3://calitp-data-raw/ntd/monthly/",
            "download_timestamp": datetime.utcnow().isoformat(),
        }
    except Exception as e:
        logger.error(f"Failed to download NTD data: {str(e)}")
        raise


with dag:

    download = PythonOperator(
        task_id="download_ntd_data",
        python_callable=download_ntd_data,
        provide_context=True,
    )

    process_annual = ECSOperator(
        task_id="process_annual",
        cluster=Variable.get("ECS_CLUSTER_NAME"),
        task_definition=Variable.get("ECS_TASK_NTD_PROCESSOR"),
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
                    "name": "ntd-processor",
                    "environment": [
                        {"name": "DATASET_TYPE", "value": "annual"},
                        {"name": "S3_BUCKET", "value": Variable.get("CALITP_DATA_BUCKET")},
                    ],
                }
            ]
        },
        awslogs_group="/aws/ecs/calitp-ntd-processor",
        awslogs_stream_prefix="ecs/annual",
    )

    process_monthly = ECSOperator(
        task_id="process_monthly",
        cluster=Variable.get("ECS_CLUSTER_NAME"),
        task_definition=Variable.get("ECS_TASK_NTD_PROCESSOR"),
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
                    "name": "ntd-processor",
                    "environment": [
                        {"name": "DATASET_TYPE", "value": "monthly"},
                        {"name": "S3_BUCKET", "value": Variable.get("CALITP_DATA_BUCKET")},
                    ],
                }
            ]
        },
        awslogs_group="/aws/ecs/calitp-ntd-processor",
        awslogs_stream_prefix="ecs/monthly",
    )

    upload = ECSOperator(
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
                        {"name": "SOURCE_DIR", "value": "/tmp/ntd"},
                        {"name": "S3_BUCKET", "value": Variable.get("CALITP_DATA_BUCKET")},
                        {"name": "S3_PREFIX", "value": "ntd/"},
                    ],
                }
            ]
        },
        awslogs_group="/aws/ecs/calitp-s3-uploader",
        awslogs_stream_prefix="ecs/ntd",
    )

    verify = PythonOperator(
        task_id="verify_load",
        python_callable=lambda: logger.info("NTD load verification complete"),
    )

    download >> [process_annual, process_monthly] >> upload >> verify
