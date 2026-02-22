"""Notification utility functions for Airflow DAGs."""

import logging
import json
from typing import Optional, Dict, Any
import boto3
import requests
from airflow.models import Variable
from botocore.exceptions import ClientError

logger = logging.getLogger(__name__)

sns_client = boto3.client("sns", region_name="us-west-2")


def send_sns_alert(
    subject: str,
    message: str,
    topic_arn: Optional[str] = None,
) -> bool:
    """
    Send an alert via AWS SNS.

    Args:
        subject (str): Email subject
        message (str): Email body message
        topic_arn (Optional[str]): SNS topic ARN; uses CALITP_SNS_TOPIC_ARN if not provided

    Returns:
        bool: True if sent successfully

    Raises:
        ClientError: If SNS publish fails
    """
    try:
        topic_arn = topic_arn or Variable.get("CALITP_SNS_TOPIC_ARN")
        response = sns_client.publish(
            TopicArn=topic_arn,
            Subject=subject,
            Message=message,
        )
        logger.info(f"SNS alert sent with message ID: {response['MessageId']}")
        return True
    except ClientError as e:
        logger.error(f"Failed to send SNS alert: {str(e)}")
        raise
    except Exception as e:
        logger.error(f"Unexpected error sending SNS alert: {str(e)}")
        raise


def send_slack_notification(
    message: str,
    webhook_url: Optional[str] = None,
    channel: Optional[str] = None,
    username: str = "Airflow Bot",
    color: str = "#439FE0",
) -> bool:
    """
    Send a message to Slack via webhook.

    Args:
        message (str): Message text
        webhook_url (Optional[str]): Slack webhook URL; uses SLACK_WEBHOOK_URL if not provided
        channel (Optional[str]): Slack channel (overrides webhook default)
        username (str): Bot username
        color (str): Message color (hex)

    Returns:
        bool: True if sent successfully

    Raises:
        requests.RequestException: If request fails
    """
    try:
        webhook_url = webhook_url or Variable.get("SLACK_WEBHOOK_URL")

        payload = {
            "username": username,
            "attachments": [
                {
                    "color": color,
                    "text": message,
                }
            ],
        }

        if channel:
            payload["channel"] = channel

        response = requests.post(webhook_url, json=payload, timeout=10)
        response.raise_for_status()
        logger.info("Slack notification sent successfully")
        return True
    except requests.RequestException as e:
        logger.error(f"Failed to send Slack notification: {str(e)}")
        raise
    except Exception as e:
        logger.error(f"Unexpected error sending Slack notification: {str(e)}")
        raise


def send_slack_blocks(
    blocks: list,
    webhook_url: Optional[str] = None,
    channel: Optional[str] = None,
) -> bool:
    """
    Send a Slack message using Block Kit format.

    Args:
        blocks (list): List of Block Kit block objects
        webhook_url (Optional[str]): Slack webhook URL
        channel (Optional[str]): Slack channel

    Returns:
        bool: True if sent successfully

    Raises:
        requests.RequestException: If request fails
    """
    try:
        webhook_url = webhook_url or Variable.get("SLACK_WEBHOOK_URL")

        payload = {"blocks": blocks}
        if channel:
            payload["channel"] = channel

        response = requests.post(webhook_url, json=payload, timeout=10)
        response.raise_for_status()
        logger.info("Slack block message sent successfully")
        return True
    except requests.RequestException as e:
        logger.error(f"Failed to send Slack blocks: {str(e)}")
        raise


def on_failure_callback(context: Dict[str, Any]) -> None:
    """
    Callback function for task failures.

    Args:
        context (Dict): Airflow task context
    """
    task_instance = context["task_instance"]
    dag_id = context["dag"].dag_id
    task_id = task_instance.task_id
    execution_date = context["execution_date"]
    log_url = task_instance.log_url

    subject = f"Airflow Task Failed: {dag_id}.{task_id}"
    message = f"""
Task Failed Notification

DAG: {dag_id}
Task: {task_id}
Execution Date: {execution_date}
Status: FAILED

Log: {log_url}

Exception:
{str(context.get('exception', 'No exception information'))}
"""

    try:
        send_sns_alert(subject, message)
        logger.info("Failure callback executed successfully")
    except Exception as e:
        logger.error(f"Error in failure callback: {str(e)}")


def on_success_callback(context: Dict[str, Any]) -> None:
    """
    Callback function for task success.

    Args:
        context (Dict): Airflow task context
    """
    task_instance = context["task_instance"]
    dag_id = context["dag"].dag_id
    task_id = task_instance.task_id
    execution_date = context["execution_date"]
    duration = (context["end_date"] - context["start_date"]).total_seconds()

    blocks = [
        {
            "type": "header",
            "text": {
                "type": "plain_text",
                "text": f"Task Completed: {dag_id}",
            },
        },
        {
            "type": "section",
            "fields": [
                {
                    "type": "mrkdwn",
                    "text": f"*DAG:*\n{dag_id}",
                },
                {
                    "type": "mrkdwn",
                    "text": f"*Task:*\n{task_id}",
                },
                {
                    "type": "mrkdwn",
                    "text": f"*Execution Date:*\n{execution_date}",
                },
                {
                    "type": "mrkdwn",
                    "text": f"*Duration:*\n{duration:.1f}s",
                },
            ],
        },
    ]

    try:
        send_slack_blocks(blocks)
        logger.info("Success callback executed successfully")
    except Exception as e:
        logger.error(f"Error in success callback: {str(e)}")


def dag_failure_alert(context: Dict[str, Any]) -> None:
    """
    Alert function for entire DAG failure.

    Args:
        context (Dict): Airflow DAG context
    """
    dag_run = context["dag_run"]
    dag_id = dag_run.dag_id
    execution_date = dag_run.execution_date

    subject = f"Airflow DAG Failed: {dag_id}"
    message = f"""
DAG Failure Notification

DAG: {dag_id}
Execution Date: {execution_date}
Status: FAILED

Please check the Airflow UI for details.
"""

    try:
        send_sns_alert(subject, message)
        logger.info("DAG failure alert sent")
    except Exception as e:
        logger.error(f"Error sending DAG failure alert: {str(e)}")
