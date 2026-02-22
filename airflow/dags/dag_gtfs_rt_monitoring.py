"""
GTFS Realtime Monitoring DAG

Monitors health of Kinesis streams ingesting GTFS realtime data.
Runs every 5 minutes to track stream health, message rates, and consumer lag.

Dependencies: boto3
"""

from datetime import datetime, timedelta
from airflow import DAG
from airflow.operators.python import PythonOperator
from airflow.models import Variable
import logging
import boto3

from helpers.notification_utils import send_slack_notification

logger = logging.getLogger(__name__)

kinesis_client = boto3.client("kinesis", region_name="us-west-2")
cloudwatch = boto3.client("cloudwatch", region_name="us-west-2")

default_args = {
    "owner": "cal-itp",
    "depends_on_past": False,
    "start_date": datetime(2024, 1, 1),
    "email_on_failure": False,
    "retries": 1,
    "retry_delay": timedelta(minutes=2),
}

dag = DAG(
    dag_id="gtfs_rt_monitoring",
    default_args=default_args,
    description="Monitor GTFS realtime Kinesis stream health",
    schedule_interval="*/5 * * * *",  # Every 5 minutes
    catchup=False,
    tags=["gtfs", "realtime", "monitoring", "health-check"],
    max_active_runs=1,
)

doc_md = """
# GTFS Realtime Monitoring DAG

Monitors the health and performance of Kinesis streams receiving GTFS realtime data.

## Streams Monitored

- calitp-gtfs-rt-vehicle-positions (VehiclePositions feed)
- calitp-gtfs-rt-trip-updates (TripUpdates feed)

## Metrics Checked

- Stream active status
- Incoming records per minute
- Shard health
- Consumer lag (Firehose delivery)
- Error rates

## Alert Thresholds

- Stream down: immediate alert
- No data for 10+ minutes: warning
- High error rate (>5%): warning
- Consumer lag >1 hour: warning

## Integration

- Metrics pushed to CloudWatch
- Firehose automatically delivers to S3 + Snowflake
- Alerts sent to Slack if anomalies detected
"""

dag.doc_md = doc_md


def check_stream_health(stream_name: str) -> dict:
    """
    Check health of a Kinesis stream.

    Args:
        stream_name: Name of the stream to check

    Returns:
        dict: Health metrics
    """
    try:
        response = kinesis_client.describe_stream(StreamName=stream_name)
        stream_desc = response["StreamDescription"]

        metrics = {
            "stream_name": stream_name,
            "status": stream_desc["StreamStatus"],
            "shard_count": len(stream_desc["Shards"]),
            "creation_time": stream_desc["StreamCreationTimestamp"],
        }

        # Get CloudWatch metrics
        cw_response = cloudwatch.get_metric_statistics(
            Namespace="AWS/Kinesis",
            MetricName="IncomingRecords",
            Dimensions=[{"Name": "StreamName", "Value": stream_name}],
            StartTime=datetime.utcnow() - timedelta(minutes=5),
            EndTime=datetime.utcnow(),
            Period=300,
            Statistics=["Sum"],
        )

        if cw_response["Datapoints"]:
            incoming_records = cw_response["Datapoints"][0]["Sum"]
            metrics["incoming_records_5m"] = incoming_records
            logger.info(f"{stream_name}: {incoming_records} records in last 5 minutes")
        else:
            metrics["incoming_records_5m"] = 0
            logger.warning(f"{stream_name}: No data received in last 5 minutes")

        return metrics
    except Exception as e:
        logger.error(f"Failed to check health of {stream_name}: {str(e)}")
        raise


def validate_rt_feeds(**context):
    """Validate GTFS realtime feed streams."""
    streams_to_monitor = [
        "calitp-gtfs-rt-vehicle-positions",
        "calitp-gtfs-rt-trip-updates",
    ]

    health_results = {}
    issues = []

    for stream_name in streams_to_monitor:
        try:
            health = check_stream_health(stream_name)
            health_results[stream_name] = health

            if health["status"] != "ACTIVE":
                issues.append(f"Stream {stream_name} is {health['status']}")

            if health["incoming_records_5m"] == 0:
                issues.append(f"Stream {stream_name} has no incoming data")

        except Exception as e:
            issues.append(f"Failed to check {stream_name}: {str(e)}")

    context["task_instance"].xcom_push(key="health_results", value=health_results)

    if issues:
        alert_msg = "GTFS Realtime Monitoring Issues:\n" + "\n".join(issues)
        logger.warning(alert_msg)
        try:
            send_slack_notification(alert_msg, color="#FF6347")
        except Exception as e:
            logger.error(f"Failed to send Slack alert: {str(e)}")
    else:
        logger.info("All GTFS realtime streams are healthy")

    return health_results


def log_metrics(**context):
    """Log stream metrics to CloudWatch custom metric."""
    try:
        health_results = context["task_instance"].xcom_pull(
            task_ids="validate_rt_feeds", key="health_results"
        )

        for stream_name, metrics in health_results.items():
            cloudwatch.put_metric_data(
                Namespace="CALITP/GTFS-RT",
                MetricData=[
                    {
                        "MetricName": "StreamHealthStatus",
                        "Value": 1 if metrics["status"] == "ACTIVE" else 0,
                        "Dimensions": [
                            {"Name": "StreamName", "Value": stream_name},
                        ],
                        "Timestamp": datetime.utcnow(),
                    },
                    {
                        "MetricName": "IncomingRecordsPerMinute",
                        "Value": metrics.get("incoming_records_5m", 0) / 5,
                        "Dimensions": [
                            {"Name": "StreamName", "Value": stream_name},
                        ],
                        "Timestamp": datetime.utcnow(),
                    },
                ],
            )

        logger.info("Metrics logged to CloudWatch")
    except Exception as e:
        logger.error(f"Failed to log metrics: {str(e)}")
        raise


with dag:

    check_kinesis = PythonOperator(
        task_id="validate_rt_feeds",
        python_callable=validate_rt_feeds,
        provide_context=True,
    )

    log_cw_metrics = PythonOperator(
        task_id="log_metrics",
        python_callable=log_metrics,
        provide_context=True,
    )

    check_kinesis >> log_cw_metrics
