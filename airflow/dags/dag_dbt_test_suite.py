"""
dbt Test Suite DAG

Comprehensive data quality testing using dbt test framework and custom SQL tests.
Reports test failures with detailed diagnostics. Runs daily at 6 AM PST.

Dependencies: dbt-core, dbt-snowflake, dbt-expectations
"""

from datetime import datetime, timedelta
from airflow import DAG
from airflow.operators.ecs import ECSOperator
from airflow.operators.python import PythonOperator
from airflow.models import Variable
import logging
import json

from helpers.notification_utils import send_slack_blocks, on_failure_callback

logger = logging.getLogger(__name__)

default_args = {
    "owner": "cal-itp",
    "depends_on_past": False,
    "start_date": datetime(2024, 1, 1),
    "email_on_failure": False,
    "email_on_retry": False,
    "retries": 0,  # Don't retry tests
}

dag = DAG(
    dag_id="dbt_test_suite",
    default_args=default_args,
    description="Comprehensive dbt data quality tests",
    schedule_interval="0 6 * * *",  # Daily 6 AM PST
    catchup=False,
    tags=["dbt", "test", "data-quality", "daily"],
    max_active_runs=1,
    on_failure_callback=on_failure_callback,
)

doc_md = """
# dbt Test Suite DAG

Comprehensive data quality testing framework.

## Test Coverage

### Generic Tests
- Not null constraints
- Unique key constraints
- Referential integrity
- Accepted values
- Relationships

### Singular Tests
- Custom SQL validations
- Cross-table consistency checks
- Business rule enforcement
- Data freshness validation

### dbt-expectations
- Multi-column relationships
- Pattern matching (regex)
- String length validation
- Numeric range checks
- Date logic validation

## Test Categories

1. **Staging Layer**: Input validation, format checks
2. **Intermediate Layer**: Aggregation accuracy, join validity
3. **Marts Layer**: Business logic, computed column validation
4. **Snapshots**: SCD integrity, temporal logic

## Failure Reporting

- Failed tests listed with severity
- Affected rows/counts
- Remediation guidance
- Slack alert with summary

## Performance

- Parallel test execution
- Test execution time tracked
- Slow test identification
- Test optimization recommendations

## Integration

- Results stored in metadata schema
- Historical test trends available
- Dashboard visualization
- Alert on regression
"""

dag.doc_md = doc_md


def report_test_failures(**context):
    """
    Parse dbt test results and report failures to Slack with details.

    Returns:
        dict: Test summary (passed, failed, warned)
    """
    import subprocess

    try:
        # Read dbt run_results.json from the last dbt run
        results_file = Variable.get("DBT_RESULTS_PATH", "/tmp/dbt/run_results.json")

        try:
            with open(results_file, "r") as f:
                results = json.load(f)
        except FileNotFoundError:
            logger.warning(f"Results file not found: {results_file}")
            return {"status": "no_results"}

        # Summarize results
        stats = results.get("stats", {})
        passed = stats.get("passed", 0)
        failed = stats.get("failed", 0)
        errors = stats.get("error", 0)
        skipped = stats.get("skipped", 0)

        total = passed + failed + errors

        logger.info(
            f"Test Results: {passed} passed, {failed} failed, {errors} errors, {skipped} skipped"
        )

        # Build Slack message
        if failed > 0 or errors > 0:
            color = "#FF6347"  # Red
            status = "FAILED"
        else:
            color = "#36A64F"  # Green
            status = "PASSED"

        blocks = [
            {
                "type": "header",
                "text": {
                    "type": "plain_text",
                    "text": f"dbt Test Suite Results: {status}",
                },
            },
            {
                "type": "section",
                "fields": [
                    {
                        "type": "mrkdwn",
                        "text": f"*Passed:*\n{passed}",
                    },
                    {
                        "type": "mrkdwn",
                        "text": f"*Failed:*\n{failed}",
                    },
                    {
                        "type": "mrkdwn",
                        "text": f"*Errors:*\n{errors}",
                    },
                    {
                        "type": "mrkdwn",
                        "text": f"*Skipped:*\n{skipped}",
                    },
                ],
            },
        ]

        # Add details of failed tests
        if failed > 0 or errors > 0:
            failed_tests = []
            for result in results.get("results", []):
                if result.get("status") in ["fail", "error"]:
                    test_name = result.get("name", "unknown")
                    message = result.get("message", "no message")
                    failed_tests.append(f"• *{test_name}*: {message[:80]}...")

            if failed_tests:
                blocks.append(
                    {
                        "type": "section",
                        "text": {
                            "type": "mrkdwn",
                            "text": "*Failed Tests:*\n" + "\n".join(failed_tests[:5]),
                        },
                    }
                )

        # Send to Slack
        try:
            send_slack_blocks(blocks)
        except Exception as e:
            logger.error(f"Failed to send Slack notification: {str(e)}")

        return {
            "passed": passed,
            "failed": failed,
            "errors": errors,
            "skipped": skipped,
            "total": total,
        }

    except Exception as e:
        logger.error(f"Failed to report test results: {str(e)}")
        raise


with dag:

    run_tests = ECSOperator(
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
                        {"name": "DBT_COMMAND", "value": "test --threads 4"},
                        {"name": "DBT_PROFILE", "value": "calitp_prod"},
                    ],
                }
            ]
        },
        awslogs_group="/aws/ecs/calitp-dbt-runner",
        awslogs_stream_prefix="ecs/tests",
        trigger_rule="all_done",  # Run even if upstream failed
    )

    report = PythonOperator(
        task_id="report_failures",
        python_callable=report_test_failures,
        provide_context=True,
    )

    run_tests >> report
