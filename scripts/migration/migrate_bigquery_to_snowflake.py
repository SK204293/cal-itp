#!/usr/bin/env python3
"""
BigQuery to Snowflake Migration

Exports tables from BigQuery to GCS as Parquet files, then copies to S3
and loads into Snowflake. Includes validation and progress reporting.
"""

import logging
import os
import sys
import json
from datetime import datetime
from typing import Dict, List, Optional, Tuple

from google.cloud import bigquery, storage as gcs_storage
import boto3
import snowflake.connector
from tqdm import tqdm

# Configure logging
logging.basicConfig(
    level=os.getenv("LOG_LEVEL", "INFO"),
    format="%(asctime)s - %(name)s - %(levelname)s - %(message)s",
)
logger = logging.getLogger(__name__)

# Configuration
GCP_PROJECT = os.getenv("GCP_PROJECT")
GCS_BUCKET = os.getenv("GCS_BUCKET")
GCS_PREFIX = os.getenv("GCS_PREFIX", "bq_export")

S3_BUCKET = os.getenv("S3_BUCKET")
S3_PREFIX = os.getenv("S3_PREFIX", "migration")
AWS_REGION = os.getenv("AWS_REGION", "us-west-2")

SNOWFLAKE_ACCOUNT = os.getenv("SNOWFLAKE_ACCOUNT")
SNOWFLAKE_USER = os.getenv("SNOWFLAKE_USER")
SNOWFLAKE_PASSWORD = os.getenv("SNOWFLAKE_PASSWORD")
SNOWFLAKE_DATABASE = os.getenv("SNOWFLAKE_DATABASE", "RAW")
SNOWFLAKE_WAREHOUSE = os.getenv("SNOWFLAKE_WAREHOUSE", "COMPUTE_WH")

# Tables to migrate: {bq_dataset.table: snowflake_schema.table}
TABLES_TO_MIGRATE = {
    "transit.stops": "GTFS_SCHEDULE.STOPS",
    "transit.routes": "GTFS_SCHEDULE.ROUTES",
    "transit.trips": "GTFS_SCHEDULE.TRIPS",
    "transit.stop_times": "GTFS_SCHEDULE.STOP_TIMES",
    "payments.rides": "PAYMENTS.RIDES",
    "payments.authorizations": "PAYMENTS.AUTHORIZATIONS",
}


class BigQueryToSnowfakeMigration:
    """Orchestrate migration from BigQuery to Snowflake."""

    def __init__(self):
        """Initialize clients."""
        self.bq_client = bigquery.Client(project=GCP_PROJECT)
        self.gcs_client = gcs_storage.Client(project=GCP_PROJECT)
        self.s3_client = boto3.client("s3", region_name=AWS_REGION)
        self.snowflake_conn = None

        self.metrics = {
            "tables_exported": 0,
            "tables_copied": 0,
            "tables_loaded": 0,
            "tables_failed": 0,
            "total_rows_exported": 0,
            "total_rows_loaded": 0,
            "total_bytes": 0,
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

    def export_bq_table_to_gcs(self, bq_table: str) -> Optional[List[str]]:
        """
        Export BigQuery table to GCS as Parquet.

        Args:
            bq_table: Table in format 'dataset.table'

        Returns:
            List of GCS file URIs, or None if failed
        """
        try:
            logger.info(f"Exporting BigQuery table: {bq_table}")

            # Get row count
            query = f"SELECT COUNT(*) as cnt FROM `{GCP_PROJECT}.{bq_table}`"
            result = self.bq_client.query(query).result()
            row_count = list(result)[0]["cnt"]
            logger.info(f"Table size: {row_count} rows")

            # Create export job
            dataset_id, table_id = bq_table.split(".")
            table = self.bq_client.get_table(f"{dataset_id}.{table_id}")

            gcs_uri = f"gs://{GCS_BUCKET}/{GCS_PREFIX}/{bq_table}/*.parquet"
            job_config = bigquery.ExtractJobConfig()
            job_config.destination_format = bigquery.DestinationFormat.PARQUET
            job_config.compression = bigquery.Compression.SNAPPY

            extract_job = self.bq_client.extract_table(
                table, gcs_uri, job_config=job_config
            )
            extract_job.result()

            logger.info(f"Export complete: {gcs_uri}")
            self.metrics["tables_exported"] += 1
            self.metrics["total_rows_exported"] += row_count

            # List exported files
            bucket = self.gcs_client.bucket(GCS_BUCKET)
            blobs = list(
                bucket.list_blobs(prefix=f"{GCS_PREFIX}/{bq_table}/")
            )
            uris = [f"gs://{GCS_BUCKET}/{blob.name}" for blob in blobs]

            logger.info(f"Exported {len(uris)} parquet files")
            return uris

        except Exception as e:
            logger.error(f"Error exporting {bq_table}: {e}")
            self.metrics["tables_failed"] += 1
            return None

    def copy_gcs_to_s3(self, gcs_uri: str) -> Optional[str]:
        """
        Copy file from GCS to S3.

        Args:
            gcs_uri: GCS file URI (gs://bucket/path)

        Returns:
            S3 object key, or None if failed
        """
        try:
            # Parse GCS URI
            gcs_bucket, gcs_path = gcs_uri.replace("gs://", "").split("/", 1)

            # Download from GCS
            bucket = self.gcs_client.bucket(gcs_bucket)
            blob = bucket.blob(gcs_path)
            data = blob.download_as_bytes()

            # Upload to S3
            s3_key = f"{S3_PREFIX}/{gcs_path.split('/')[-2]}/{gcs_path.split('/')[-1]}"
            self.s3_client.put_object(
                Bucket=S3_BUCKET, Key=s3_key, Body=data
            )

            self.metrics["total_bytes"] += len(data)
            return s3_key

        except Exception as e:
            logger.error(f"Error copying {gcs_uri} to S3: {e}")
            return None

    def load_s3_to_snowflake(
        self, s3_path: str, sf_table: str
    ) -> bool:
        """
        Load Parquet data from S3 into Snowflake.

        Args:
            s3_path: S3 object key
            sf_table: Snowflake table in format 'schema.table'

        Returns:
            True if successful, False otherwise
        """
        try:
            logger.info(f"Loading S3 data to Snowflake: {sf_table}")

            cursor = self.snowflake_conn.cursor()

            # Create temporary stage
            stage_name = f"temp_migration_{int(datetime.now().timestamp())}"
            stage_url = f"s3://{S3_BUCKET}/{s3_path}"

            cursor.execute(
                f"""
                CREATE TEMPORARY STAGE {stage_name}
                URL = '{stage_url}'
                """
            )

            # Load from stage
            cursor.execute(
                f"COPY INTO {sf_table} FROM @{stage_name} FILE_FORMAT = (TYPE = PARQUET)"
            )

            # Get row count
            cursor.execute(f"SELECT COUNT(*) FROM {sf_table}")
            row_count = cursor.fetchone()[0]

            logger.info(
                f"Loaded {row_count} rows into {sf_table}"
            )
            self.metrics["tables_loaded"] += 1
            self.metrics["total_rows_loaded"] += row_count

            return True

        except Exception as e:
            logger.error(f"Error loading to Snowflake: {e}")
            self.metrics["tables_failed"] += 1
            return False

    def validate_row_counts(self, bq_table: str, sf_table: str) -> bool:
        """
        Compare row counts between BigQuery and Snowflake.

        Args:
            bq_table: BigQuery table
            sf_table: Snowflake table

        Returns:
            True if counts match, False otherwise
        """
        try:
            # Get BQ row count
            query = f"SELECT COUNT(*) as cnt FROM `{GCP_PROJECT}.{bq_table}`"
            result = self.bq_client.query(query).result()
            bq_count = list(result)[0]["cnt"]

            # Get Snowflake row count
            cursor = self.snowflake_conn.cursor()
            cursor.execute(f"SELECT COUNT(*) FROM {sf_table}")
            sf_count = cursor.fetchone()[0]

            logger.info(
                f"{bq_table}: BQ={bq_count}, Snowflake={sf_count}"
            )

            if bq_count == sf_count:
                logger.info("Row counts match!")
                return True
            else:
                logger.warning(
                    f"Row count mismatch! Difference: {abs(bq_count - sf_count)}"
                )
                return False

        except Exception as e:
            logger.error(f"Error validating: {e}")
            return False

    def migrate_table(self, bq_table: str, sf_table: str) -> bool:
        """
        Migrate a single table end-to-end.

        Args:
            bq_table: BigQuery table
            sf_table: Snowflake table

        Returns:
            True if successful, False otherwise
        """
        try:
            logger.info(f"Migrating {bq_table} -> {sf_table}")

            # Export
            gcs_uris = self.export_bq_table_to_gcs(bq_table)
            if not gcs_uris:
                return False

            # Copy to S3
            s3_keys = []
            for gcs_uri in gcs_uris:
                s3_key = self.copy_gcs_to_s3(gcs_uri)
                if s3_key:
                    s3_keys.append(s3_key)

            if not s3_keys:
                logger.error(f"Failed to copy all files for {bq_table}")
                return False

            # Load into Snowflake
            for s3_key in s3_keys:
                if not self.load_s3_to_snowflake(s3_key, sf_table):
                    return False

            # Validate
            if not self.validate_row_counts(bq_table, sf_table):
                logger.warning(f"Validation failed for {sf_table}")
                return False

            logger.info(f"Successfully migrated {bq_table}")
            self.metrics["tables_copied"] += 1
            return True

        except Exception as e:
            logger.error(f"Error migrating {bq_table}: {e}")
            self.metrics["tables_failed"] += 1
            return False

    def run(self) -> None:
        """Run the migration."""
        try:
            logger.info("=== BigQuery to Snowflake Migration ===")

            self.connect_snowflake()

            # Migrate tables
            for bq_table, sf_table in TABLES_TO_MIGRATE.items():
                self.migrate_table(bq_table, sf_table)

            logger.info(f"Migration metrics: {json.dumps(self.metrics)}")

        except Exception as e:
            logger.error(f"Fatal error: {e}")
            raise
        finally:
            if self.snowflake_conn:
                self.snowflake_conn.close()


def main():
    """Entry point."""
    migration = BigQueryToSnowfakeMigration()
    migration.run()


if __name__ == "__main__":
    main()
