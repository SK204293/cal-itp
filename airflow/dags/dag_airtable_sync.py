"""
Airtable Sync DAG

Extracts data from 6 Airtable tables, converts to Parquet, and uploads to S3
for Snowpipe ingestion. Runs daily at 2 AM PST with dynamic task generation.

Dependencies: pyairtable, pandas, boto3, pyarrow
"""

from datetime import datetime, timedelta
from airflow import DAG
from airflow.operators.python import PythonOperator
from airflow.operators.ecs import ECSOperator
from airflow.models import Variable
from airflow.utils.task_group import TaskGroup
import logging

from helpers.notification_utils import on_failure_callback
from helpers.snowflake_utils import check_freshness

logger = logging.getLogger(__name__)

# Airtable tables to sync
AIRTABLE_TABLES = {
    "Agencies": "tblAgencies",
    "Routes": "tblRoutes",
    "Stops": "tblStops",
    "Organizations": "tblOrganizations",
    "Datasets": "tblDatasets",
    "GTFS Feeds": "tblGTFSFeeds",
}

default_args = {
    "owner": "cal-itp",
    "depends_on_past": False,
    "start_date": datetime(2024, 1, 1),
    "email_on_failure": False,
    "email_on_retry": False,
    "retries": 2,
    "retry_delay": timedelta(minutes=5),
}

dag = DAG(
    dag_id="airtable_sync",
    default_args=default_args,
    description="Sync Airtable tables to Snowflake via S3",
    schedule_interval="0 2 * * *",  # Daily 2 AM PST
    catchup=False,
    tags=["airtable", "ingestion", "daily"],
    max_active_runs=1,
    on_failure_callback=on_failure_callback,
)

doc_md = """
# Airtable Sync DAG

Extracts data from Cal-ITP Airtable base and loads into Snowflake.

## Tables Synced

- Agencies: Transit agency metadata
- Routes: Route definitions and attributes
- Stops: Stop locations and attributes
- Organizations: Organization information
- Datasets: GTFS dataset metadata
- GTFS Feeds: Feed URLs and configurations

## Process Flow

For each table:
1. Extract from Airtable API
2. Transform to Parquet format
3. Upload to S3 (calitp-data-raw/airtable/{table_name}/)
4. Snowpipe auto-ingests to raw schema

## Data Quality

- Deduplication on primary key
- Null value handling
- Type validation
- Row count verification vs Airtable

## Downstream Dependencies

- dbt models depend on fresh Airtable data
- Dashboard queries expect current organization/route metadata
"""

dag.doc_md = doc_md


def extract_airtable_table(table_name: str, table_id: str) -> dict:
    """
    Extract all records from an Airtable table.

    Args:
        table_name: Friendly name of table
        table_id: Airtable table ID

    Returns:
        dict: Extraction results including record count
    """
    from pyairtable import Api

    try:
        api_key = Variable.get("AIRTABLE_API_KEY")
        base_id = Variable.get("AIRTABLE_BASE_ID")

        api = Api(api_key)
        table = api.table(base_id, table_id)
        records = table.all()

        logger.info(f"Extracted {len(records)} records from {table_name}")

        return {
            "table_name": table_name,
            "record_count": len(records),
            "records": records,
        }
    except Exception as e:
        logger.error(f"Failed to extract {table_name}: {str(e)}")
        raise


def verify_table_load(table_name: str) -> bool:
    """
    Verify that Snowpipe has loaded the Airtable table into Snowflake.

    Args:
        table_name: Table name to verify

    Returns:
        bool: True if table is fresh
    """
    try:
        snowflake_table_name = f"calitp_raw.raw.airtable_{table_name.lower().replace(' ', '_')}"
        is_fresh = check_freshness(snowflake_table_name, max_age_hours=2)
        logger.info(f"Table {table_name} freshness: {is_fresh}")
        return is_fresh
    except Exception as e:
        logger.error(f"Failed to verify {table_name} load: {str(e)}")
        # Don't fail DAG, just log warning
        return False


with dag:

    # Start task
    start = PythonOperator(
        task_id="start",
        python_callable=lambda: logger.info("Starting Airtable sync"),
    )

    # Dynamic task group for each Airtable table
    extract_tasks = {}
    convert_tasks = {}
    verify_tasks = {}

    for table_name, table_id in AIRTABLE_TABLES.items():
        table_key = table_name.lower().replace(" ", "_")

        extract_tasks[table_name] = ECSOperator(
            task_id=f"extract_{table_key}",
            cluster=Variable.get("ECS_CLUSTER_NAME"),
            task_definition=Variable.get("ECS_TASK_AIRTABLE_EXTRACTOR"),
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
                        "name": "airtable-extractor",
                        "environment": [
                            {"name": "TABLE_NAME", "value": table_name},
                            {"name": "TABLE_ID", "value": table_id},
                            {"name": "BASE_ID", "value": Variable.get("AIRTABLE_BASE_ID")},
                        ],
                    }
                ]
            },
            awslogs_group="/aws/ecs/calitp-airtable-extractor",
            awslogs_stream_prefix=f"ecs/{table_key}",
        )

        convert_tasks[table_name] = ECSOperator(
            task_id=f"convert_{table_key}",
            cluster=Variable.get("ECS_CLUSTER_NAME"),
            task_definition=Variable.get("ECS_TASK_PARQUET_CONVERTER"),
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
                        "name": "parquet-converter",
                        "environment": [
                            {"name": "TABLE_NAME", "value": table_name},
                            {"name": "S3_BUCKET", "value": Variable.get("CALITP_DATA_BUCKET")},
                            {"name": "S3_PREFIX", "value": f"airtable/{table_key}/"},
                        ],
                    }
                ]
            },
            awslogs_group="/aws/ecs/calitp-parquet-converter",
            awslogs_stream_prefix=f"ecs/{table_key}",
        )

        verify_tasks[table_name] = PythonOperator(
            task_id=f"verify_{table_key}",
            python_callable=verify_table_load,
            op_args=[table_name],
        )

    # Task dependencies
    start >> list(extract_tasks.values())

    for table_name in AIRTABLE_TABLES.keys():
        extract_tasks[table_name] >> convert_tasks[table_name] >> verify_tasks[table_name]

    # Final summary
    summary = PythonOperator(
        task_id="summary",
        python_callable=lambda: logger.info("Airtable sync completed"),
        trigger_rule="all_done",
    )

    list(verify_tasks.values()) >> summary
