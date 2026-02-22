#!/usr/bin/env python3
"""
Data Quality Checks

Runs dbt tests, checks source freshness, validates Snowpipe status,
and reports results to Slack.
"""

import logging
import os
import json
import subprocess
from datetime import datetime, timedelta
from typing import Dict, List, Optional

import snowflake.connector
import requests

# Configure logging
logging.basicConfig(
    level=os.getenv("LOG_LEVEL", "INFO"),
    format="%(asctime)s - %(name)s - %(levelname)s - %(message)s",
)
logger = logging.getLogger(__name__)

# Configuration
SNOWFLAKE_ACCOUNT = os.getenv("SNOWFLAKE_ACCOUNT")
SNOWFLAKE_USER = os.getenv("SNOWFLAKE_USER")
SNOWFLAKE_PASSWORD = os.getenv("SNOWFLAKE_PASSWORD")
SNOWFLAKE_DATABASE = os.getenv("SNOWFLAKE_DATABASE", "RAW")
SNOWFLAKE_WAREHOUSE = os.getenv("SNOWFLAKE_WAREHOUSE", "COMPUTE_WH")

DBT_PROJECT_DIR = os.getenv("DBT_PROJECT_DIR", "./dbt")
DBT_TARGET = os.getenv("DBT_TARGET", "prod")

SLACK_WEBHOOK = os.getenv("SLACK_WEBHOOK")


class DataQualityChecker:
    """Run comprehensive data quality checks."""

    def __init__(self):
        """Initialize checker."""
        self.snowflake_conn = None
        self.results = {
            "timestamp": datetime.now().isoformat(),
            "checks": {
                "dbt_tests": None,
                "source_freshness": None,
                "snowpipe_status": None,
            },
            "summary": {
                "passed": 0,
                "failed": 0,
                "warnings": 0,
            }
        }

    def connect_snowflake(self) -> None:
        """Establish Snowflake connection."""
        try:
            logger.info("Connecting to Snowflake...")
            self.snowflake_conn = snowflake.connector.connect(
                account=SNOWFLAKE_ACCOUNT,
                user=SNOWFLAKE_USER,
                password=SNOWFLAKE_PASSWORD,
                warehouse=SNOWFLAKE_WAREHOUSE,
                database=SNOWFLAKE_DATABASE,
            )
            logger.info("Connected to Snowflake")
        except Exception as e:
            logger.error(f"Failed to connect: {e}")
            raise

    def run_dbt_tests(self) -> Dict:
        """
        Run dbt test suite.

        Returns:
            Dict of test results
        """
        try:
            logger.info("Running dbt tests...")

            result = subprocess.run(
                ["dbt", "test", "--target", DBT_TARGET, "--profiles-dir", f"{DBT_PROJECT_DIR}/profiles"],
                cwd=DBT_PROJECT_DIR,
                capture_output=True,
                text=True,
                timeout=600,
            )

            test_result = {
                "status": "PASSED" if result.returncode == 0 else "FAILED",
                "exit_code": result.returncode,
                "output": result.stdout,
            }

            if result.returncode == 0:
                self.results["summary"]["passed"] += 1
                logger.info("dbt tests passed")
            else:
                self.results["summary"]["failed"] += 1
                logger.error("dbt tests failed")
                logger.error(result.stderr)

            return test_result

        except subprocess.TimeoutExpired:
            logger.error("dbt tests timed out")
            self.results["summary"]["failed"] += 1
            return {"status": "TIMEOUT", "error": "Tests exceeded 10 minute timeout"}
        except Exception as e:
            logger.error(f"Error running dbt tests: {e}")
            self.results["summary"]["failed"] += 1
            return {"status": "ERROR", "error": str(e)}

    def check_source_freshness(self) -> Dict:
        """
        Check dbt source freshness.

        Returns:
            Dict of freshness results
        """
        try:
            logger.info("Checking source freshness...")

            result = subprocess.run(
                ["dbt", "source", "freshness", "--target", DBT_TARGET, "--profiles-dir", f"{DBT_PROJECT_DIR}/profiles"],
                cwd=DBT_PROJECT_DIR,
                capture_output=True,
                text=True,
                timeout=300,
            )

            freshness_result = {
                "status": "PASSED" if result.returncode == 0 else "FAILED",
                "exit_code": result.returncode,
                "output": result.stdout,
            }

            if result.returncode == 0:
                self.results["summary"]["passed"] += 1
                logger.info("Source freshness check passed")
            else:
                # Extract freshness violations
                if "ERROR" in result.stdout:
                    self.results["summary"]["failed"] += 1
                else:
                    self.results["summary"]["warnings"] += 1

                logger.warning("Source freshness warnings detected")
                logger.warning(result.stdout)

            return freshness_result

        except Exception as e:
            logger.error(f"Error checking source freshness: {e}")
            self.results["summary"]["failed"] += 1
            return {"status": "ERROR", "error": str(e)}

    def check_snowpipe_status(self) -> Dict:
        """
        Check Snowpipe auto-ingest pipeline status.

        Returns:
            Dict of Snowpipe status
        """
        try:
            logger.info("Checking Snowpipe status...")

            cursor = self.snowflake_conn.cursor()

            # Query Snowpipe history
            cursor.execute("""
                SELECT
                    pipe_name,
                    notification_channel,
                    last_notification_channel_error_message,
                    credits_used,
                    bytes_inserted,
                    files_inserted,
                    created_on,
                    last_run_time
                FROM INFORMATION_SCHEMA.PIPE_EXECUTION_STATS
                WHERE last_run_time > CURRENT_TIMESTAMP - INTERVAL '24 hours'
                ORDER BY last_run_time DESC
            """)

            pipes = cursor.fetchall()
            columns = [desc[0] for desc in cursor.description]

            snowpipes = []
            pipe_status = "PASSED"

            for pipe in pipes:
                pipe_dict = dict(zip(columns, pipe))
                snowpipes.append(pipe_dict)

                # Check for errors
                if pipe_dict.get("last_notification_channel_error_message"):
                    pipe_status = "FAILED"

                logger.info(
                    f"Pipe: {pipe_dict['pipe_name']}, "
                    f"Files: {pipe_dict['files_inserted']}, "
                    f"Bytes: {pipe_dict['bytes_inserted']}"
                )

            if pipe_status == "PASSED":
                self.results["summary"]["passed"] += 1
            else:
                self.results["summary"]["failed"] += 1

            return {
                "status": pipe_status,
                "pipes": [
                    {k: str(v) if not isinstance(v, (int, float)) else v
                     for k, v in p.items()}
                    for p in snowpipes
                ],
            }

        except Exception as e:
            logger.error(f"Error checking Snowpipe status: {e}")
            self.results["summary"]["failed"] += 1
            return {"status": "ERROR", "error": str(e)}

    def check_table_row_counts(self) -> Dict:
        """
        Check key table row counts for anomalies.

        Returns:
            Dict of row count checks
        """
        try:
            logger.info("Checking table row counts...")

            cursor = self.snowflake_conn.cursor()

            tables_to_check = [
                "RAW.GTFS_SCHEDULE.STOPS",
                "RAW.GTFS_SCHEDULE.ROUTES",
                "RAW.GTFS_SCHEDULE.TRIPS",
                "RAW.PAYMENTS.RIDES",
            ]

            row_counts = {}
            row_count_status = "PASSED"

            for table in tables_to_check:
                cursor.execute(f"SELECT COUNT(*) FROM {table}")
                count = cursor.fetchone()[0]
                row_counts[table] = count

                # Check for anomalies (tables with 0 rows)
                if count == 0:
                    row_count_status = "WARNING"
                    self.results["summary"]["warnings"] += 1
                    logger.warning(f"Table {table} has 0 rows")

                logger.info(f"{table}: {count:,} rows")

            if row_count_status == "PASSED":
                self.results["summary"]["passed"] += 1

            return {
                "status": row_count_status,
                "row_counts": row_counts,
            }

        except Exception as e:
            logger.error(f"Error checking row counts: {e}")
            return {"status": "ERROR", "error": str(e)}

    def send_slack_notification(self) -> None:
        """Send results to Slack."""
        if not SLACK_WEBHOOK:
            logger.debug("Slack webhook not configured, skipping notification")
            return

        try:
            logger.info("Sending Slack notification...")

            # Determine color based on results
            if self.results["summary"]["failed"] > 0:
                color = "danger"
                emoji = "❌"
            elif self.results["summary"]["warnings"] > 0:
                color = "warning"
                emoji = "⚠️"
            else:
                color = "good"
                emoji = "✅"

            # Build message
            message = {
                "attachments": [
                    {
                        "color": color,
                        "title": f"{emoji} Data Quality Check Report",
                        "text": f"Timestamp: {self.results['timestamp']}",
                        "fields": [
                            {
                                "title": "Passed Checks",
                                "value": str(self.results["summary"]["passed"]),
                                "short": True,
                            },
                            {
                                "title": "Failed Checks",
                                "value": str(self.results["summary"]["failed"]),
                                "short": True,
                            },
                            {
                                "title": "Warnings",
                                "value": str(self.results["summary"]["warnings"]),
                                "short": True,
                            },
                            {
                                "title": "dbt Tests",
                                "value": self.results["checks"]["dbt_tests"].get("status", "UNKNOWN"),
                                "short": True,
                            },
                            {
                                "title": "Source Freshness",
                                "value": self.results["checks"]["source_freshness"].get("status", "UNKNOWN"),
                                "short": True,
                            },
                            {
                                "title": "Snowpipe Status",
                                "value": self.results["checks"]["snowpipe_status"].get("status", "UNKNOWN"),
                                "short": True,
                            },
                        ],
                    }
                ]
            }

            response = requests.post(SLACK_WEBHOOK, json=message, timeout=30)
            response.raise_for_status()

            logger.info("Slack notification sent")

        except Exception as e:
            logger.error(f"Error sending Slack notification: {e}")

    def run(self) -> None:
        """Run all quality checks."""
        try:
            logger.info("=== Data Quality Checks ===")

            self.connect_snowflake()

            # Run all checks
            self.results["checks"]["dbt_tests"] = self.run_dbt_tests()
            self.results["checks"]["source_freshness"] = self.check_source_freshness()
            self.results["checks"]["snowpipe_status"] = self.check_snowpipe_status()
            self.results["checks"]["row_counts"] = self.check_table_row_counts()

            # Send notifications
            self.send_slack_notification()

            # Log summary
            logger.info(f"Quality check summary: {json.dumps(self.results['summary'])}")

            # Exit with error code if any checks failed
            if self.results["summary"]["failed"] > 0:
                sys.exit(1)

        except Exception as e:
            logger.error(f"Fatal error: {e}")
            raise
        finally:
            if self.snowflake_conn:
                self.snowflake_conn.close()


def main():
    """Entry point."""
    import sys
    checker = DataQualityChecker()
    checker.run()


if __name__ == "__main__":
    main()
