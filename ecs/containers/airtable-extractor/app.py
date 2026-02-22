#!/usr/bin/env python3
"""
Airtable Data Extractor

Extracts records from Airtable using the REST API, handles nested fields,
and uploads data to S3 in Parquet format for ingestion into Snowflake.
"""

import logging
import os
import json
import tempfile
from datetime import datetime
from pathlib import Path
from typing import Any, Dict, List, Optional
import traceback

import boto3
import pandas as pd
import requests
from botocore.exceptions import ClientError

# Configure logging
logging.basicConfig(
    level=os.getenv("LOG_LEVEL", "INFO"),
    format="%(asctime)s - %(name)s - %(levelname)s - %(message)s",
)
logger = logging.getLogger(__name__)

# Configuration
AIRTABLE_API_KEY = os.getenv("AIRTABLE_API_KEY")
AIRTABLE_BASE_ID = os.getenv("AIRTABLE_BASE_ID")

S3_BUCKET = os.getenv("S3_BUCKET", "calitp-data-staged")
S3_PREFIX = os.getenv("S3_PREFIX", "airtable")
REGION = os.getenv("AWS_REGION", "us-west-2")

AIRTABLE_API_BASE = "https://api.airtable.com/v0"


class AirtableExtractor:
    """Extract data from Airtable."""

    def __init__(self):
        """Initialize the Airtable extractor."""
        if not AIRTABLE_API_KEY:
            raise ValueError("AIRTABLE_API_KEY environment variable required")
        if not AIRTABLE_BASE_ID:
            raise ValueError("AIRTABLE_BASE_ID environment variable required")

        self.api_key = AIRTABLE_API_KEY
        self.base_id = AIRTABLE_BASE_ID
        self.s3_client = boto3.client("s3", region_name=REGION)
        self.session = requests.Session()
        self.session.headers.update({"Authorization": f"Bearer {self.api_key}"})

        self.metrics = {
            "tables_extracted": 0,
            "tables_failed": 0,
            "total_records": 0,
            "bytes_uploaded": 0,
        }

    def get_table_list(self) -> List[Dict[str, str]]:
        """
        Fetch list of tables in the Airtable base.

        Returns:
            List of table metadata dicts
        """
        try:
            url = f"{AIRTABLE_API_BASE}/{self.base_id}/metadata/tables"
            response = self.session.get(url)
            response.raise_for_status()

            tables = response.json().get("tables", [])
            logger.info(f"Found {len(tables)} tables in base {self.base_id}")
            return tables

        except requests.RequestException as e:
            logger.error(f"Error fetching table list: {e}")
            raise

    def flatten_record(self, record: Dict[str, Any]) -> Dict[str, Any]:
        """
        Flatten nested Airtable record fields.

        Converts nested objects/arrays to JSON strings for Snowflake VARIANT columns.

        Args:
            record: Airtable record with fields

        Returns:
            Flattened record dict
        """
        flattened = {
            "id": record.get("id"),
            "created_time": record.get("createdTime"),
        }

        fields = record.get("fields", {})
        for key, value in fields.items():
            if isinstance(value, (dict, list)):
                # Store complex types as JSON strings
                flattened[key] = json.dumps(value)
            else:
                flattened[key] = value

        return flattened

    def extract_table(self, table_name: str) -> Optional[List[Dict[str, Any]]]:
        """
        Extract all records from a single Airtable table with pagination.

        Args:
            table_name: Name of the table to extract

        Returns:
            List of records, or None if failed
        """
        try:
            logger.info(f"Extracting table: {table_name}")

            all_records = []
            offset = None
            page_count = 0

            while True:
                url = f"{AIRTABLE_API_BASE}/{self.base_id}/{table_name}"
                params = {"pageSize": 100}

                if offset:
                    params["offset"] = offset

                response = self.session.get(url, params=params)
                response.raise_for_status()

                data = response.json()
                records = data.get("records", [])

                # Flatten each record
                flattened_records = [self.flatten_record(r) for r in records]
                all_records.extend(flattened_records)

                page_count += 1
                logger.debug(f"Fetched page {page_count}: {len(records)} records")

                # Check for next page
                offset = data.get("offset")
                if not offset:
                    break

            logger.info(f"Extracted {len(all_records)} records from {table_name}")
            return all_records

        except requests.RequestException as e:
            logger.error(f"Error extracting table {table_name}: {e}")
            return None
        except Exception as e:
            logger.error(f"Unexpected error extracting {table_name}: {e}")
            return None

    def records_to_parquet(
        self, records: List[Dict[str, Any]], table_name: str
    ) -> Optional[Path]:
        """
        Convert records to Parquet format.

        Args:
            records: List of records
            table_name: Table name for metadata

        Returns:
            Path to Parquet file, or None if failed
        """
        try:
            if not records:
                logger.warning(f"No records to convert for {table_name}")
                return None

            df = pd.DataFrame(records)

            # Add metadata columns
            df["_load_ts"] = pd.Timestamp.now()
            df["_source_table"] = table_name

            # Save to temporary Parquet file
            temp_dir = Path(tempfile.gettempdir())
            parquet_path = temp_dir / f"{table_name}_{datetime.now().strftime('%Y%m%d_%H%M%S')}.parquet"

            df.to_parquet(parquet_path, index=False, compression="snappy")

            logger.info(
                f"Converted {len(df)} records to Parquet: {parquet_path.stat().st_size} bytes"
            )
            return parquet_path

        except Exception as e:
            logger.error(f"Error converting {table_name} to Parquet: {e}")
            return None

    def upload_to_s3(self, parquet_path: Path, table_name: str) -> Optional[str]:
        """
        Upload Parquet file to S3.

        Args:
            parquet_path: Path to Parquet file
            table_name: Airtable table name

        Returns:
            S3 object key, or None if failed
        """
        try:
            today = datetime.now().strftime("%Y-%m-%d")
            s3_key = f"{S3_PREFIX}/table_name={table_name}/dt={today}/{table_name}.parquet"

            logger.info(f"Uploading to s3://{S3_BUCKET}/{s3_key}")

            with open(parquet_path, "rb") as f:
                self.s3_client.upload_fileobj(
                    f,
                    S3_BUCKET,
                    s3_key,
                    ExtraArgs={
                        "ContentType": "application/octet-stream",
                        "Metadata": {
                            "table_name": table_name,
                            "loaded_at": datetime.now().isoformat(),
                        },
                    },
                )

            file_size = parquet_path.stat().st_size
            self.metrics["bytes_uploaded"] += file_size
            logger.info(f"Successfully uploaded {file_size} bytes to {s3_key}")
            return s3_key

        except ClientError as e:
            logger.error(f"S3 upload error: {e}")
            return None

    def process_table(self, table: Dict[str, str]) -> bool:
        """
        Process a single Airtable table end-to-end.

        Args:
            table: Table metadata dict

        Returns:
            True if successful, False otherwise
        """
        table_name = table.get("name")
        parquet_path = None

        try:
            logger.info(f"Processing table: {table_name}")

            # Extract
            records = self.extract_table(table_name)
            if not records:
                logger.warning(f"No records extracted from {table_name}")
                return False

            # Convert to Parquet
            parquet_path = self.records_to_parquet(records, table_name)
            if not parquet_path:
                return False

            # Upload to S3
            self.upload_to_s3(parquet_path, table_name)

            self.metrics["tables_extracted"] += 1
            self.metrics["total_records"] += len(records)
            logger.info(f"Successfully processed table: {table_name}")
            return True

        except Exception as e:
            logger.error(f"Error processing table {table_name}: {e}")
            logger.error(traceback.format_exc())
            self.metrics["tables_failed"] += 1
            return False

        finally:
            if parquet_path and parquet_path.exists():
                parquet_path.unlink()

    def run(self) -> None:
        """Run the Airtable extractor."""
        try:
            logger.info("Starting Airtable extractor")

            tables = self.get_table_list()
            logger.info(f"Processing {len(tables)} tables")

            for table in tables:
                self.process_table(table)

            logger.info(f"Extraction metrics: {json.dumps(self.metrics)}")

        except Exception as e:
            logger.error(f"Fatal error in Airtable extractor: {e}")
            logger.error(traceback.format_exc())
            raise


def main():
    """Entry point."""
    extractor = AirtableExtractor()
    extractor.run()


if __name__ == "__main__":
    main()
