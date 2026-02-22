#!/usr/bin/env python3
"""
Pipeline Reconciliation

Compares S3 file counts with Snowflake table counts,
checks for missing files and duplicate loads.
"""

import logging
import os
import json
from datetime import datetime
from typing import Dict, List, Optional, Tuple

import boto3
import snowflake.connector

# Configure logging
logging.basicConfig(
    level=os.getenv("LOG_LEVEL", "INFO"),
    format="%(asctime)s - %(name)s - %(levelname)s - %(message)s",
)
logger = logging.getLogger(__name__)

# Configuration
S3_BUCKET = os.getenv("S3_BUCKET", "calitp-data-staged")
AWS_REGION = os.getenv("AWS_REGION", "us-west-2")

SNOWFLAKE_ACCOUNT = os.getenv("SNOWFLAKE_ACCOUNT")
SNOWFLAKE_USER = os.getenv("SNOWFLAKE_USER")
SNOWFLAKE_PASSWORD = os.getenv("SNOWFLAKE_PASSWORD")
SNOWFLAKE_DATABASE = os.getenv("SNOWFLAKE_DATABASE", "RAW")
SNOWFLAKE_WAREHOUSE = os.getenv("SNOWFLAKE_WAREHOUSE", "COMPUTE_WH")

# Pipeline mappings: {s3_prefix: snowflake_table}
PIPELINE_MAPPINGS = {
    "gtfs_schedule": "GTFS_SCHEDULE",
    "gtfs_realtime": "GTFS_REALTIME",
    "payments": "PAYMENTS",
    "airtable": "AIRTABLE",
}


class PipelineReconciliation:
    """Reconcile S3 and Snowflake data."""

    def __init__(self):
        """Initialize reconciliation."""
        self.s3_client = boto3.client("s3", region_name=AWS_REGION)
        self.snowflake_conn = None
        self.report = {
            "timestamp": datetime.now().isoformat(),
            "pipelines": [],
            "summary": {
                "total_s3_files": 0,
                "total_sf_rows": 0,
                "missing_files": 0,
                "duplicate_loads": 0,
                "discrepancies": 0,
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

    def count_s3_files(self, s3_prefix: str) -> Tuple[int, List[str]]:
        """
        Count Parquet files in S3 prefix.

        Args:
            s3_prefix: S3 prefix to scan

        Returns:
            Tuple of (file_count, file_list)
        """
        try:
            logger.info(f"Counting files in s3://{S3_BUCKET}/{s3_prefix}/")

            paginator = self.s3_client.get_paginator("list_objects_v2")
            pages = paginator.paginate(
                Bucket=S3_BUCKET,
                Prefix=s3_prefix,
            )

            files = []
            for page in pages:
                if "Contents" in page:
                    for obj in page["Contents"]:
                        if obj["Key"].endswith(".parquet"):
                            files.append(obj["Key"])

            logger.info(f"Found {len(files)} parquet files in {s3_prefix}")
            return len(files), files

        except Exception as e:
            logger.error(f"Error counting S3 files: {e}")
            return 0, []

    def count_snowflake_rows(self, schema: str) -> Dict[str, int]:
        """
        Count rows in Snowflake tables by schema.

        Args:
            schema: Snowflake schema name

        Returns:
            Dict of table_name -> row_count
        """
        try:
            logger.info(f"Counting rows in Snowflake schema: {schema}")

            cursor = self.snowflake_conn.cursor()

            # Get all tables in schema
            cursor.execute(f"""
                SELECT TABLE_NAME
                FROM INFORMATION_SCHEMA.TABLES
                WHERE TABLE_SCHEMA = '{schema}' AND TABLE_TYPE = 'BASE TABLE'
            """)

            tables = [row[0] for row in cursor.fetchall()]
            row_counts = {}

            for table in tables:
                cursor.execute(f"SELECT COUNT(*) FROM {schema}.{table}")
                count = cursor.fetchone()[0]
                row_counts[table] = count
                logger.debug(f"  {schema}.{table}: {count:,} rows")

            return row_counts

        except Exception as e:
            logger.error(f"Error counting Snowflake rows: {e}")
            return {}

    def check_snowpipe_load_history(self, schema: str) -> Dict[str, any]:
        """
        Check Snowpipe copy history for duplicates or errors.

        Args:
            schema: Snowflake schema name

        Returns:
            Dict of Snowpipe status
        """
        try:
            cursor = self.snowflake_conn.cursor()

            # Query copy history
            cursor.execute(f"""
                SELECT
                    file_name,
                    status,
                    rows_loaded,
                    rows_parsed,
                    first_error_message,
                    last_load_time
                FROM SNOWFLAKE.ACCOUNT_USAGE.COPY_HISTORY
                WHERE schema_name = '{schema}'
                AND last_load_time > CURRENT_TIMESTAMP - INTERVAL '7 days'
                ORDER BY last_load_time DESC
            """)

            load_history = []
            errors = []
            duplicates = []
            file_names_seen = set()

            for row in cursor.fetchall():
                file_name, status, rows_loaded, rows_parsed, error_msg, load_time = row

                load_record = {
                    "file_name": file_name,
                    "status": status,
                    "rows_loaded": rows_loaded,
                    "rows_parsed": rows_parsed,
                    "error": error_msg,
                    "load_time": str(load_time),
                }

                load_history.append(load_record)

                # Check for errors
                if status != "LOADED":
                    errors.append(load_record)

                # Check for duplicates
                if file_name in file_names_seen:
                    duplicates.append(file_name)
                file_names_seen.add(file_name)

            return {
                "total_loads": len(load_history),
                "successful_loads": len([l for l in load_history if l["status"] == "LOADED"]),
                "failed_loads": len(errors),
                "duplicate_files": len(duplicates),
                "errors": errors,
                "duplicates": list(set(duplicates)),
            }

        except Exception as e:
            logger.error(f"Error checking Snowpipe history: {e}")
            return {}

    def reconcile_pipeline(self, s3_prefix: str, sf_schema: str) -> Dict:
        """
        Reconcile a single pipeline.

        Args:
            s3_prefix: S3 prefix
            sf_schema: Snowflake schema

        Returns:
            Dict of reconciliation results
        """
        try:
            logger.info(f"Reconciling {s3_prefix} -> {sf_schema}")

            # Get S3 file count
            s3_file_count, s3_files = self.count_s3_files(s3_prefix)
            self.report["summary"]["total_s3_files"] += s3_file_count

            # Get Snowflake row counts
            sf_row_counts = self.count_snowflake_rows(sf_schema)
            total_sf_rows = sum(sf_row_counts.values())
            self.report["summary"]["total_sf_rows"] += total_sf_rows

            # Check Snowpipe status
            snowpipe_status = self.check_snowpipe_load_history(sf_schema)

            # Reconciliation result
            result = {
                "s3_prefix": s3_prefix,
                "sf_schema": sf_schema,
                "s3_file_count": s3_file_count,
                "sf_row_counts": sf_row_counts,
                "total_sf_rows": total_sf_rows,
                "snowpipe_status": snowpipe_status,
                "discrepancies": [],
            }

            # Check for discrepancies
            if s3_file_count > 0 and total_sf_rows == 0:
                result["discrepancies"].append("Files in S3 but no rows in Snowflake")
                self.report["summary"]["missing_files"] += 1

            if snowpipe_status.get("duplicate_files", 0) > 0:
                result["discrepancies"].append(
                    f"Found {snowpipe_status['duplicate_files']} duplicate file loads"
                )
                self.report["summary"]["duplicate_loads"] += snowpipe_status["duplicate_files"]

            if snowpipe_status.get("failed_loads", 0) > 0:
                result["discrepancies"].append(
                    f"Found {snowpipe_status['failed_loads']} failed Snowpipe loads"
                )
                self.report["summary"]["discrepancies"] += snowpipe_status["failed_loads"]

            logger.info(f"Reconciliation complete: {len(result['discrepancies'])} issues found")

            return result

        except Exception as e:
            logger.error(f"Error reconciling {s3_prefix}: {e}")
            return {
                "s3_prefix": s3_prefix,
                "sf_schema": sf_schema,
                "error": str(e),
            }

    def generate_report(self) -> str:
        """
        Generate reconciliation report.

        Returns:
            Formatted report string
        """
        report_text = "=== Pipeline Reconciliation Report ===\n"
        report_text += f"Generated: {self.report['timestamp']}\n\n"

        report_text += "Summary:\n"
        report_text += f"  Total S3 Files: {self.report['summary']['total_s3_files']}\n"
        report_text += f"  Total Snowflake Rows: {self.report['summary']['total_sf_rows']:,}\n"
        report_text += f"  Missing Files: {self.report['summary']['missing_files']}\n"
        report_text += f"  Duplicate Loads: {self.report['summary']['duplicate_loads']}\n"
        report_text += f"  Discrepancies: {self.report['summary']['discrepancies']}\n\n"

        report_text += "Pipeline Details:\n"
        for pipeline in self.report["pipelines"]:
            report_text += f"\n  {pipeline['s3_prefix']} -> {pipeline['sf_schema']}:\n"
            report_text += f"    S3 Files: {pipeline['s3_file_count']}\n"
            report_text += f"    SF Rows: {pipeline['total_sf_rows']:,}\n"

            if pipeline.get("discrepancies"):
                report_text += "    Issues:\n"
                for issue in pipeline["discrepancies"]:
                    report_text += f"      - {issue}\n"

        return report_text

    def run(self) -> None:
        """Run reconciliation."""
        try:
            logger.info("=== Pipeline Reconciliation ===")

            self.connect_snowflake()

            # Reconcile each pipeline
            for s3_prefix, sf_schema in PIPELINE_MAPPINGS.items():
                result = self.reconcile_pipeline(s3_prefix, sf_schema)
                self.report["pipelines"].append(result)

            # Print report
            report_text = self.generate_report()
            print(report_text)

            # Log as JSON
            logger.info(f"Report: {json.dumps(self.report)}")

            # Exit with error if discrepancies found
            if self.report["summary"]["discrepancies"] > 0:
                logger.error(f"Found {self.report['summary']['discrepancies']} discrepancies")
                import sys
                sys.exit(1)

        except Exception as e:
            logger.error(f"Fatal error: {e}")
            raise
        finally:
            if self.snowflake_conn:
                self.snowflake_conn.close()


def main():
    """Entry point."""
    reconciler = PipelineReconciliation()
    reconciler.run()


if __name__ == "__main__":
    main()
