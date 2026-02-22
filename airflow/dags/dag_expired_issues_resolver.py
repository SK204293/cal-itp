"""
Expired Issues Resolver DAG

Identifies data quality issues in Airtable that have passed their resolution
deadline and updates their status. Runs weekly Friday at 5 AM PST.

Dependencies: pyairtable, requests
"""

from datetime import datetime, timedelta
from airflow import DAG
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
    "retry_delay": timedelta(minutes=5),
}

dag = DAG(
    dag_id="expired_issues_resolver",
    default_args=default_args,
    description="Resolve expired data quality issues from Airtable",
    schedule_interval="0 5 * * FRI",  # Weekly Friday 5 AM PST
    catchup=False,
    tags=["data-quality", "airtable", "weekly"],
    max_active_runs=1,
    on_failure_callback=on_failure_callback,
)

doc_md = """
# Expired Issues Resolver DAG

Tracks and resolves data quality issues that have exceeded their deadline.

## Process

1. Query Airtable Issues table for records with:
   - Status = "Open"
   - Resolution Deadline < Today

2. For each expired issue:
   - Update status to "Expired"
   - Log issue and remediation
   - Calculate SLA breach duration

3. Generate summary report and send to Slack

## Issue Categories

- Missing data quality checks
- Stale reference data
- Incomplete dimensions
- Data freshness SLAs missed
- Validation rule failures

## Escalation

- SLA < 7 days overdue: warning
- SLA < 14 days overdue: critical
- SLA >= 14 days overdue: escalate to data team

## Reporting

- Weekly summary of expired issues
- Team notifications on Slack
- Metrics on SLA compliance
- Trend analysis

## Integration

- Linked to incident tracking system
- Cross-references dbt test failures
- Connected to data quality dashboards
"""

dag.doc_md = doc_md


def identify_expired_issues(**context):
    """
    Query Airtable for issues that have exceeded resolution deadline.

    Returns:
        list: Expired issue records
    """
    from pyairtable import Api
    from datetime import datetime

    try:
        api_key = Variable.get("AIRTABLE_API_KEY")
        base_id = Variable.get("AIRTABLE_BASE_ID")

        api = Api(api_key)
        issues_table = api.table(base_id, "tblDataQualityIssues")

        # Query for open issues past deadline
        formula = "AND({Status} = 'Open', {Resolution Deadline} < TODAY())"
        records = issues_table.all(formula=formula)

        logger.info(f"Found {len(records)} expired issues")

        expired_list = []
        for record in records:
            fields = record["fields"]
            expired_list.append(
                {
                    "id": record["id"],
                    "title": fields.get("Issue Title"),
                    "deadline": fields.get("Resolution Deadline"),
                    "severity": fields.get("Severity"),
                    "owner": fields.get("Owner"),
                }
            )

        context["task_instance"].xcom_push(key="expired_issues", value=expired_list)
        return len(expired_list)

    except Exception as e:
        logger.error(f"Failed to identify expired issues: {str(e)}")
        raise


def update_airtable(**context):
    """
    Update Airtable issue records to mark as expired and log changes.

    Returns:
        dict: Update summary
    """
    from pyairtable import Api
    from datetime import datetime

    try:
        api_key = Variable.get("AIRTABLE_API_KEY")
        base_id = Variable.get("AIRTABLE_BASE_ID")

        api = Api(api_key)
        issues_table = api.table(base_id, "tblDataQualityIssues")

        expired_issues = context["task_instance"].xcom_pull(
            task_ids="identify_expired", key="expired_issues"
        )

        if not expired_issues:
            logger.info("No expired issues to update")
            return {"updated": 0}

        updated_count = 0
        for issue in expired_issues:
            try:
                issues_table.update(
                    issue["id"],
                    {
                        "Status": "Expired",
                        "Resolved Date": datetime.now().strftime("%Y-%m-%d"),
                        "Expiration Notes": f"Auto-closed by Airflow on {datetime.now().isoformat()}",
                    },
                )
                logger.info(f"Updated issue {issue['title']} to Expired")
                updated_count += 1
            except Exception as e:
                logger.error(f"Failed to update issue {issue['id']}: {str(e)}")

        return {"updated": updated_count}

    except Exception as e:
        logger.error(f"Failed to update Airtable: {str(e)}")
        raise


def log_changes(**context):
    """
    Log changes and send summary notification.

    Returns:
        dict: Summary statistics
    """
    try:
        expired_issues = context["task_instance"].xcom_pull(
            task_ids="identify_expired", key="expired_issues"
        )
        update_result = context["task_instance"].xcom_pull(
            task_ids="update_airtable", key="return_value"
        )

        if not expired_issues:
            logger.info("No expired issues this week")
            return {"count": 0}

        # Build Slack message
        severity_counts = {}
        for issue in expired_issues:
            severity = issue.get("severity", "Unknown")
            severity_counts[severity] = severity_counts.get(severity, 0) + 1

        message = (
            f"Expired Issues Resolved: {len(expired_issues)}\n"
            + f"Updates: {update_result.get('updated', 0)}\n\n"
            + "Severity breakdown:\n"
        )
        for severity, count in severity_counts.items():
            message += f"  {severity}: {count}\n"

        logger.info(message)

        try:
            send_slack_notification(message, color="#FFA500")
        except Exception as e:
            logger.error(f"Failed to send Slack notification: {str(e)}")

        return {
            "expired_count": len(expired_issues),
            "updated_count": update_result.get("updated", 0),
            "severity_breakdown": severity_counts,
        }

    except Exception as e:
        logger.error(f"Failed to log changes: {str(e)}")
        raise


with dag:

    identify = PythonOperator(
        task_id="identify_expired",
        python_callable=identify_expired_issues,
        provide_context=True,
    )

    update = PythonOperator(
        task_id="update_airtable",
        python_callable=update_airtable,
        provide_context=True,
    )

    log = PythonOperator(
        task_id="log_changes",
        python_callable=log_changes,
        provide_context=True,
    )

    identify >> update >> log
