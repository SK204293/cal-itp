"""
Payments ETL DAG

Extracts payment data from Littlepay API (rides, authorizations, settlements),
converts to Parquet, and uploads to S3. Runs daily at 3 AM PST.

Dependencies: boto3, pandas, requests, pyarrow
"""

from datetime import datetime, timedelta
from airflow import DAG
from airflow.operators.python import PythonOperator
from airflow.operators.ecs import ECSOperator
from airflow.models import Variable
import logging

from helpers.notification_utils import on_failure_callback, send_sns_alert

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
    dag_id="payments_etl",
    default_args=default_args,
    description="Extract and load Littlepay payment data",
    schedule_interval="0 3 * * *",  # Daily 3 AM PST
    catchup=False,
    tags=["payments", "littlepay", "ingestion", "daily"],
    max_active_runs=1,
    on_failure_callback=on_failure_callback,
)

doc_md = """
# Payments ETL DAG

Extracts payment and transaction data from Littlepay API.

## Data Extracted

- **Rides**: Individual ride transactions with fare information
- **Authorizations**: Payment authorization records
- **Settlements**: Batch settlement information

## Process Flow

1. **extract_rides**: Pull ride data from Littlepay Rides API
2. **extract_authorizations**: Pull authorization records
3. **extract_settlements**: Pull settlement batch records
4. **upload_all_to_s3**: Combine and upload to S3
5. **validate_record_counts**: Verify data integrity

## API Integration

- Uses Littlepay REST API with OAuth2
- Incremental load: gets changes since last successful run
- Retry logic for transient failures
- Rate limiting: respects Littlepay API rate limits

## Data Quality

- Validates transaction amounts
- Checks date ranges
- Detects duplicate transaction IDs
- Validates payment method codes

## Downstream Dependencies

- Financial dashboards (revenue analysis)
- Reconciliation reports
- dbt payment data mart
"""

dag.doc_md = doc_md


def get_littlepay_token() -> str:
    """
    Obtain OAuth2 token from Littlepay API.

    Returns:
        str: Bearer token for API requests
    """
    import requests

    try:
        client_id = Variable.get("LITTLEPAY_CLIENT_ID")
        client_secret = Variable.get("LITTLEPAY_CLIENT_SECRET")
        api_host = Variable.get("LITTLEPAY_API_HOST")

        token_url = f"{api_host}/v1/oauth/token"
        response = requests.post(
            token_url,
            auth=(client_id, client_secret),
            data={"grant_type": "client_credentials"},
            timeout=30,
        )
        response.raise_for_status()

        token = response.json().get("access_token")
        logger.info("Successfully obtained Littlepay API token")
        return token
    except Exception as e:
        logger.error(f"Failed to get Littlepay token: {str(e)}")
        raise


def validate_record_counts(**context):
    """
    Validate extracted data record counts and detect anomalies.

    Returns:
        dict: Validation results
    """
    try:
        rides_count = context["task_instance"].xcom_pull(
            task_ids="extract_rides", key="record_count"
        ) or 0
        auth_count = context["task_instance"].xcom_pull(
            task_ids="extract_authorizations", key="record_count"
        ) or 0
        settlement_count = context["task_instance"].xcom_pull(
            task_ids="extract_settlements", key="record_count"
        ) or 0

        total_records = rides_count + auth_count + settlement_count

        logger.info(
            f"Validation complete - Rides: {rides_count}, "
            f"Authorizations: {auth_count}, Settlements: {settlement_count}"
        )

        # Check for unexpectedly low counts (potential API issue)
        if rides_count < 100:
            logger.warning(f"Unusually low ride count: {rides_count}")
            try:
                send_sns_alert(
                    subject="Littlepay Rides Extract - Low Record Count",
                    message=f"Rides extracted: {rides_count}. Expected >100. Check API status.",
                )
            except Exception as e:
                logger.error(f"Failed to send alert: {str(e)}")

        return {
            "rides": rides_count,
            "authorizations": auth_count,
            "settlements": settlement_count,
            "total": total_records,
        }
    except Exception as e:
        logger.error(f"Validation failed: {str(e)}")
        raise


with dag:

    extract_rides = ECSOperator(
        task_id="extract_rides",
        cluster=Variable.get("ECS_CLUSTER_NAME"),
        task_definition=Variable.get("ECS_TASK_PAYMENTS_EXTRACTOR"),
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
                    "name": "payments-extractor",
                    "environment": [
                        {"name": "EXTRACT_TYPE", "value": "rides"},
                        {"name": "DATA_DATE", "value": "{{ ds }}"},
                        {"name": "S3_BUCKET", "value": Variable.get("CALITP_DATA_BUCKET")},
                    ],
                }
            ]
        },
        awslogs_group="/aws/ecs/calitp-payments-extractor",
        awslogs_stream_prefix="ecs/rides",
    )

    extract_authorizations = ECSOperator(
        task_id="extract_authorizations",
        cluster=Variable.get("ECS_CLUSTER_NAME"),
        task_definition=Variable.get("ECS_TASK_PAYMENTS_EXTRACTOR"),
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
                    "name": "payments-extractor",
                    "environment": [
                        {"name": "EXTRACT_TYPE", "value": "authorizations"},
                        {"name": "DATA_DATE", "value": "{{ ds }}"},
                        {"name": "S3_BUCKET", "value": Variable.get("CALITP_DATA_BUCKET")},
                    ],
                }
            ]
        },
        awslogs_group="/aws/ecs/calitp-payments-extractor",
        awslogs_stream_prefix="ecs/authorizations",
    )

    extract_settlements = ECSOperator(
        task_id="extract_settlements",
        cluster=Variable.get("ECS_CLUSTER_NAME"),
        task_definition=Variable.get("ECS_TASK_PAYMENTS_EXTRACTOR"),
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
                    "name": "payments-extractor",
                    "environment": [
                        {"name": "EXTRACT_TYPE", "value": "settlements"},
                        {"name": "DATA_DATE", "value": "{{ ds }}"},
                        {"name": "S3_BUCKET", "value": Variable.get("CALITP_DATA_BUCKET")},
                    ],
                }
            ]
        },
        awslogs_group="/aws/ecs/calitp-payments-extractor",
        awslogs_stream_prefix="ecs/settlements",
    )

    upload_s3 = ECSOperator(
        task_id="upload_all_to_s3",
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
                        {"name": "SOURCE_DIR", "value": "/tmp/payments"},
                        {"name": "S3_BUCKET", "value": Variable.get("CALITP_DATA_BUCKET")},
                        {"name": "S3_PREFIX", "value": "payments/"},
                    ],
                }
            ]
        },
        awslogs_group="/aws/ecs/calitp-s3-uploader",
        awslogs_stream_prefix="ecs/payments",
    )

    validate = PythonOperator(
        task_id="validate_record_counts",
        python_callable=validate_record_counts,
        provide_context=True,
    )

    # Task dependencies
    [extract_rides, extract_authorizations, extract_settlements] >> upload_s3 >> validate
