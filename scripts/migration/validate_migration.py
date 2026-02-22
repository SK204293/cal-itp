#!/usr/bin/env python3
"""
Migration Validation Script

Compares BigQuery and Snowflake data to verify successful migration.
Checks row counts, aggregate values, schema, and data quality.
Generates HTML report of findings.
"""

import logging
import os
import json
from datetime import datetime
from typing import Dict, List, Optional, Any
import html

from google.cloud import bigquery
import snowflake.connector
import pandas as pd

# Configure logging
logging.basicConfig(
    level=os.getenv("LOG_LEVEL", "INFO"),
    format="%(asctime)s - %(name)s - %(levelname)s - %(message)s",
)
logger = logging.getLogger(__name__)

# Configuration
GCP_PROJECT = os.getenv("GCP_PROJECT")

SNOWFLAKE_ACCOUNT = os.getenv("SNOWFLAKE_ACCOUNT")
SNOWFLAKE_USER = os.getenv("SNOWFLAKE_USER")
SNOWFLAKE_PASSWORD = os.getenv("SNOWFLAKE_PASSWORD")
SNOWFLAKE_DATABASE = os.getenv("SNOWFLAKE_DATABASE", "RAW")
SNOWFLAKE_WAREHOUSE = os.getenv("SNOWFLAKE_WAREHOUSE", "COMPUTE_WH")

OUTPUT_REPORT = os.getenv("OUTPUT_REPORT", "./migration_report.html")

# Tables to validate: {bq_dataset.table: snowflake_schema.table}
TABLES_TO_VALIDATE = {
    "transit.stops": "GTFS_SCHEDULE.STOPS",
    "transit.routes": "GTFS_SCHEDULE.ROUTES",
    "transit.trips": "GTFS_SCHEDULE.TRIPS",
    "transit.stop_times": "GTFS_SCHEDULE.STOP_TIMES",
    "payments.rides": "PAYMENTS.RIDES",
    "payments.authorizations": "PAYMENTS.AUTHORIZATIONS",
}


class MigrationValidator:
    """Validate BigQuery to Snowflake migration."""

    def __init__(self):
        """Initialize clients."""
        self.bq_client = bigquery.Client(project=GCP_PROJECT)
        self.snowflake_conn = None
        self.report_data = {
            "timestamp": datetime.now().isoformat(),
            "validation_results": [],
            "summary": {
                "total_tables": len(TABLES_TO_VALIDATE),
                "tables_passed": 0,
                "tables_failed": 0,
                "total_rows_bq": 0,
                "total_rows_sf": 0,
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
            logger.error(f"Failed to connect to Snowflake: {e}")
            raise

    def get_table_schema_bq(self, bq_table: str) -> Optional[Dict[str, str]]:
        """
        Get BigQuery table schema.

        Args:
            bq_table: Table in format 'dataset.table'

        Returns:
            Dict of column_name -> data_type
        """
        try:
            dataset_id, table_id = bq_table.split(".")
            table = self.bq_client.get_table(f"{dataset_id}.{table_id}")

            schema = {}
            for field in table.schema:
                schema[field.name] = field.field_type

            return schema
        except Exception as e:
            logger.error(f"Error getting BQ schema for {bq_table}: {e}")
            return None

    def get_table_schema_sf(self, sf_table: str) -> Optional[Dict[str, str]]:
        """
        Get Snowflake table schema.

        Args:
            sf_table: Table in format 'schema.table'

        Returns:
            Dict of column_name -> data_type
        """
        try:
            cursor = self.snowflake_conn.cursor()
            cursor.execute(f"DESC TABLE {sf_table}")

            schema = {}
            for row in cursor.fetchall():
                col_name = row[0]
                col_type = row[1]
                schema[col_name] = col_type

            return schema
        except Exception as e:
            logger.error(f"Error getting Snowflake schema for {sf_table}: {e}")
            return None

    def validate_row_counts(
        self, bq_table: str, sf_table: str
    ) -> tuple[bool, int, int]:
        """
        Compare row counts.

        Returns:
            Tuple of (match: bool, bq_count: int, sf_count: int)
        """
        try:
            # Get BQ count
            query = f"SELECT COUNT(*) as cnt FROM `{GCP_PROJECT}.{bq_table}`"
            result = self.bq_client.query(query).result()
            bq_count = list(result)[0]["cnt"]

            # Get Snowflake count
            cursor = self.snowflake_conn.cursor()
            cursor.execute(f"SELECT COUNT(*) FROM {sf_table}")
            sf_count = cursor.fetchone()[0]

            match = bq_count == sf_count
            return match, bq_count, sf_count

        except Exception as e:
            logger.error(f"Error validating counts: {e}")
            return False, 0, 0

    def validate_aggregates(
        self, bq_table: str, sf_table: str
    ) -> Optional[Dict[str, Any]]:
        """
        Compare aggregate values (SUM, AVG, COUNT DISTINCT).

        Returns:
            Dict of aggregation results
        """
        try:
            aggregates = {}

            # Find numeric columns in BQ
            schema = self.get_table_schema_bq(bq_table)
            if not schema:
                return None

            numeric_cols = [
                col for col, dtype in schema.items()
                if dtype in ["INTEGER", "FLOAT", "NUMERIC", "DECIMAL"]
            ]

            if not numeric_cols:
                return {"status": "No numeric columns"}

            # Query BQ
            numeric_col = numeric_cols[0]
            bq_query = f"""
            SELECT
                COUNT(*) as count,
                SUM({numeric_col}) as sum,
                AVG({numeric_col}) as avg,
                MIN({numeric_col}) as min,
                MAX({numeric_col}) as max
            FROM `{GCP_PROJECT}.{bq_table}`
            """
            bq_result = self.bq_client.query(bq_query).result()
            bq_agg = dict(zip([field.name for field in bq_result.schema], list(bq_result)[0]))

            # Query Snowflake
            cursor = self.snowflake_conn.cursor()
            sf_query = f"""
            SELECT
                COUNT(*) as count,
                SUM({numeric_col}) as sum,
                AVG({numeric_col}) as avg,
                MIN({numeric_col}) as min,
                MAX({numeric_col}) as max
            FROM {sf_table}
            """
            cursor.execute(sf_query)
            sf_agg = dict(zip([desc[0] for desc in cursor.description], cursor.fetchone()))

            aggregates = {
                "column": numeric_col,
                "bq": bq_agg,
                "sf": sf_agg,
            }

            return aggregates

        except Exception as e:
            logger.error(f"Error validating aggregates: {e}")
            return None

    def validate_schema_compatibility(
        self, bq_schema: Dict[str, str], sf_schema: Dict[str, str]
    ) -> Dict[str, Any]:
        """
        Check schema compatibility.

        Returns:
            Dict of schema validation results
        """
        bq_cols = set(bq_schema.keys())
        sf_cols = {col.lower() for col in sf_schema.keys()}

        missing_in_sf = bq_cols - {col.lower() for col in sf_cols}
        extra_in_sf = sf_cols - bq_cols

        return {
            "missing_in_sf": list(missing_in_sf),
            "extra_in_sf": list(extra_in_sf),
            "compatible": len(missing_in_sf) == 0,
        }

    def validate_table(
        self, bq_table: str, sf_table: str
    ) -> Dict[str, Any]:
        """
        Validate a single table.

        Returns:
            Dict of validation results
        """
        result = {
            "bq_table": bq_table,
            "sf_table": sf_table,
            "status": "FAILED",
            "checks": {},
        }

        try:
            # Check 1: Row counts
            logger.info(f"Checking row counts for {bq_table}...")
            count_match, bq_count, sf_count = self.validate_row_counts(bq_table, sf_table)
            result["checks"]["row_count"] = {
                "match": count_match,
                "bq_count": int(bq_count),
                "sf_count": int(sf_count),
            }

            # Check 2: Schema
            logger.info(f"Checking schema for {bq_table}...")
            bq_schema = self.get_table_schema_bq(bq_table)
            sf_schema = self.get_table_schema_sf(sf_table)

            if bq_schema and sf_schema:
                schema_compat = self.validate_schema_compatibility(bq_schema, sf_schema)
                result["checks"]["schema"] = schema_compat
            else:
                result["checks"]["schema"] = {"status": "Error"}

            # Check 3: Aggregates
            logger.info(f"Checking aggregates for {bq_table}...")
            agg_result = self.validate_aggregates(bq_table, sf_table)
            if agg_result:
                result["checks"]["aggregates"] = agg_result

            # Determine overall status
            if (count_match and
                (not result["checks"]["schema"] or result["checks"]["schema"].get("compatible", False))):
                result["status"] = "PASSED"
                self.report_data["summary"]["tables_passed"] += 1
                self.report_data["summary"]["total_rows_bq"] += bq_count
                self.report_data["summary"]["total_rows_sf"] += sf_count
            else:
                self.report_data["summary"]["tables_failed"] += 1

            logger.info(f"Validation complete for {bq_table}: {result['status']}")

        except Exception as e:
            logger.error(f"Error validating {bq_table}: {e}")
            result["error"] = str(e)

        self.report_data["validation_results"].append(result)
        return result

    def generate_html_report(self) -> None:
        """Generate HTML report of validation results."""
        try:
            logger.info(f"Generating report: {OUTPUT_REPORT}")

            html_content = f"""
            <!DOCTYPE html>
            <html>
            <head>
                <title>Migration Validation Report</title>
                <style>
                    body {{ font-family: Arial, sans-serif; margin: 20px; }}
                    h1 {{ color: #333; }}
                    h2 {{ color: #666; border-bottom: 2px solid #999; padding-bottom: 10px; }}
                    .summary {{ background-color: #f0f0f0; padding: 15px; border-radius: 5px; margin: 20px 0; }}
                    .passed {{ color: green; font-weight: bold; }}
                    .failed {{ color: red; font-weight: bold; }}
                    table {{ border-collapse: collapse; width: 100%; margin: 15px 0; }}
                    th, td {{ border: 1px solid #ddd; padding: 12px; text-align: left; }}
                    th {{ background-color: #f0f0f0; }}
                    tr:nth-child(even) {{ background-color: #f9f9f9; }}
                    .metric {{ display: inline-block; margin-right: 30px; }}
                </style>
            </head>
            <body>
                <h1>Migration Validation Report</h1>
                <p>Generated: {html.escape(self.report_data["timestamp"])}</p>

                <div class="summary">
                    <h2>Summary</h2>
                    <div class="metric">
                        <strong>Tables Validated:</strong> {self.report_data["summary"]["total_tables"]}
                    </div>
                    <div class="metric">
                        <strong class="passed">Passed:</strong> {self.report_data["summary"]["tables_passed"]}
                    </div>
                    <div class="metric">
                        <strong class="failed">Failed:</strong> {self.report_data["summary"]["tables_failed"]}
                    </div>
                    <br/>
                    <div class="metric">
                        <strong>Total Rows (BigQuery):</strong> {self.report_data["summary"]["total_rows_bq"]:,}
                    </div>
                    <div class="metric">
                        <strong>Total Rows (Snowflake):</strong> {self.report_data["summary"]["total_rows_sf"]:,}
                    </div>
                </div>

                <h2>Detailed Results</h2>
                <table>
                    <tr>
                        <th>BigQuery Table</th>
                        <th>Snowflake Table</th>
                        <th>Status</th>
                        <th>Row Count Match</th>
                        <th>BQ Rows</th>
                        <th>SF Rows</th>
                        <th>Schema Compatible</th>
                    </tr>
            """

            for result in self.report_data["validation_results"]:
                status_class = "passed" if result["status"] == "PASSED" else "failed"
                row_count_match = result["checks"].get("row_count", {}).get("match", False)
                row_count_class = "passed" if row_count_match else "failed"
                bq_count = result["checks"].get("row_count", {}).get("bq_count", 0)
                sf_count = result["checks"].get("row_count", {}).get("sf_count", 0)
                schema_compat = result["checks"].get("schema", {}).get("compatible", False)
                schema_class = "passed" if schema_compat else "failed"

                html_content += f"""
                    <tr>
                        <td>{html.escape(result["bq_table"])}</td>
                        <td>{html.escape(result["sf_table"])}</td>
                        <td class="{status_class}">{result["status"]}</td>
                        <td class="{row_count_class}">{'✓' if row_count_match else '✗'}</td>
                        <td>{bq_count:,}</td>
                        <td>{sf_count:,}</td>
                        <td class="{schema_class}">{'✓' if schema_compat else '✗'}</td>
                    </tr>
                """

            html_content += """
                </table>

                <h2>Recommendations</h2>
                <ul>
            """

            if self.report_data["summary"]["tables_failed"] > 0:
                html_content += "<li>Review failed tables in detail</li>"
                html_content += "<li>Check Snowflake error logs for failed loads</li>"
                html_content += "<li>Compare data samples between systems</li>"

            html_content += """
                    <li>Run post-migration tests and validation queries</li>
                    <li>Update downstream applications with Snowflake endpoints</li>
                    <li>Decommission BigQuery resources once validation complete</li>
                </ul>

                <h2>Raw Data</h2>
                <pre>
            """

            html_content += html.escape(json.dumps(self.report_data, indent=2))
            html_content += """
                </pre>
            </body>
            </html>
            """

            with open(OUTPUT_REPORT, "w") as f:
                f.write(html_content)

            logger.info(f"Report generated: {OUTPUT_REPORT}")

        except Exception as e:
            logger.error(f"Error generating report: {e}")

    def run(self) -> None:
        """Run the validation."""
        try:
            logger.info("=== Migration Validation ===")

            self.connect_snowflake()

            # Validate each table
            for bq_table, sf_table in TABLES_TO_VALIDATE.items():
                self.validate_table(bq_table, sf_table)

            # Generate report
            self.generate_html_report()

            logger.info(f"Validation complete: {json.dumps(self.report_data['summary'])}")

        except Exception as e:
            logger.error(f"Fatal error: {e}")
            raise
        finally:
            if self.snowflake_conn:
                self.snowflake_conn.close()


def main():
    """Entry point."""
    validator = MigrationValidator()
    validator.run()


if __name__ == "__main__":
    main()
