#!/usr/bin/env python3
"""
Littlepay Payments ETL

Extracts payment data from Littlepay API (rides, authorizations, settlements),
handles OAuth2 authentication, paginates through results, and uploads to S3.
"""

import logging
import os
import json
import tempfile
from datetime import datetime, timedelta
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
LITTLEPAY_API_BASE = os.getenv("LITTLEPAY_API_BASE", "https://api.littlepay.com/api/v1")
LITTLEPAY_CLIENT_ID = os.getenv("LITTLEPAY_CLIENT_ID")
LITTLEPAY_CLIENT_SECRET = os.getenv("LITTLEPAY_CLIENT_SECRET")
LITTLEPAY_TENANT_ID = os.getenv("LITTLEPAY_TENANT_ID")

S3_BUCKET = os.getenv("S3_BUCKET", "calitp-data-staged")
S3_PREFIX = os.getenv("S3_PREFIX", "payments")
REGION = os.getenv("AWS_REGION", "us-west-2")

# Data to extract
DATA_TYPES = ["rides", "authorizations", "settlements"]


class LittlepayETL:
    """Extract data from Littlepay API."""

    def __init__(self):
        """Initialize the Littlepay ETL."""
        if not LITTLEPAY_CLIENT_ID or not LITTLEPAY_CLIENT_SECRET:
            raise ValueError(
                "LITTLEPAY_CLIENT_ID and LITTLEPAY_CLIENT_SECRET required"
            )

        self.api_base = LITTLEPAY_API_BASE
        self.client_id = LITTLEPAY_CLIENT_ID
        self.client_secret = LITTLEPAY_CLIENT_SECRET
        self.tenant_id = LITTLEPAY_TENANT_ID or "default"
        self.s3_client = boto3.client("s3", region_name=REGION)
        self.session = requests.Session()
        self.access_token = None
        self.token_expiry = None

        self.metrics = {
            "rides": 0,
            "authorizations": 0,
            "settlements": 0,
            "errors": 0,
            "bytes_uploaded": 0,
        }

    def authenticate(self) -> bool:
        """
        Authenticate with Littlepay API using OAuth2.

        Returns:
            True if successful, False otherwise
        """
        try:
            logger.info("Authenticating with Littlepay API")

            auth_url = f"{self.api_base}/auth/oauth2/token"
            data = {
                "grant_type": "client_credentials",
                "client_id": self.client_id,
                "client_secret": self.client_secret,
            }

            response = requests.post(auth_url, data=data, timeout=30)
            response.raise_for_status()

            token_data = response.json()
            self.access_token = token_data.get("access_token")
            expires_in = token_data.get("expires_in", 3600)
            self.token_expiry = datetime.now() + timedelta(seconds=expires_in - 60)

            self.session.headers.update({"Authorization": f"Bearer {self.access_token}"})
            logger.info("Authentication successful")
            return True

        except requests.RequestException as e:
            logger.error(f"Authentication failed: {e}")
            return False

    def refresh_token_if_needed(self) -> bool:
        """
        Refresh OAuth2 token if expired.

        Returns:
            True if token is valid, False if refresh failed
        """
        if self.token_expiry and datetime.now() >= self.token_expiry:
            logger.info("Token expired, refreshing")
            return self.authenticate()
        return True

    def get_rides(self, days_back: int = 1) -> Optional[List[Dict[str, Any]]]:
        """
        Fetch rides data from Littlepay API.

        Args:
            days_back: Number of days back to fetch

        Returns:
            List of ride records, or None if failed
        """
        try:
            logger.info(f"Fetching rides from last {days_back} day(s)")

            if not self.refresh_token_if_needed():
                return None

            all_records = []
            start_date = (datetime.now() - timedelta(days=days_back)).date()

            url = f"{self.api_base}/reporting/organisations/{self.tenant_id}/rides"
            params = {
                "fromDate": start_date.isoformat(),
                "pageSize": 1000,
            }

            page = 1
            while True:
                params["page"] = page
                logger.debug(f"Fetching rides page {page}")

                response = self.session.get(url, params=params, timeout=60)
                response.raise_for_status()

                data = response.json()
                records = data.get("data", [])

                if not records:
                    break

                all_records.extend(records)
                page += 1

                if not data.get("hasMore", False):
                    break

            logger.info(f"Fetched {len(all_records)} rides")
            self.metrics["rides"] += len(all_records)
            return all_records

        except requests.RequestException as e:
            logger.error(f"Error fetching rides: {e}")
            self.metrics["errors"] += 1
            return None

    def get_authorizations(self, days_back: int = 1) -> Optional[List[Dict[str, Any]]]:
        """
        Fetch authorizations data from Littlepay API.

        Args:
            days_back: Number of days back to fetch

        Returns:
            List of authorization records, or None if failed
        """
        try:
            logger.info(f"Fetching authorizations from last {days_back} day(s)")

            if not self.refresh_token_if_needed():
                return None

            all_records = []
            start_date = (datetime.now() - timedelta(days=days_back)).date()

            url = f"{self.api_base}/reporting/organisations/{self.tenant_id}/authorisations"
            params = {
                "fromDate": start_date.isoformat(),
                "pageSize": 1000,
            }

            page = 1
            while True:
                params["page"] = page
                logger.debug(f"Fetching authorizations page {page}")

                response = self.session.get(url, params=params, timeout=60)
                response.raise_for_status()

                data = response.json()
                records = data.get("data", [])

                if not records:
                    break

                all_records.extend(records)
                page += 1

                if not data.get("hasMore", False):
                    break

            logger.info(f"Fetched {len(all_records)} authorizations")
            self.metrics["authorizations"] += len(all_records)
            return all_records

        except requests.RequestException as e:
            logger.error(f"Error fetching authorizations: {e}")
            self.metrics["errors"] += 1
            return None

    def get_settlements(self, days_back: int = 7) -> Optional[List[Dict[str, Any]]]:
        """
        Fetch settlements data from Littlepay API.

        Args:
            days_back: Number of days back to fetch

        Returns:
            List of settlement records, or None if failed
        """
        try:
            logger.info(f"Fetching settlements from last {days_back} day(s)")

            if not self.refresh_token_if_needed():
                return None

            all_records = []
            start_date = (datetime.now() - timedelta(days=days_back)).date()

            url = f"{self.api_base}/reporting/organisations/{self.tenant_id}/settlements"
            params = {
                "fromDate": start_date.isoformat(),
                "pageSize": 1000,
            }

            page = 1
            while True:
                params["page"] = page
                logger.debug(f"Fetching settlements page {page}")

                response = self.session.get(url, params=params, timeout=60)
                response.raise_for_status()

                data = response.json()
                records = data.get("data", [])

                if not records:
                    break

                all_records.extend(records)
                page += 1

                if not data.get("hasMore", False):
                    break

            logger.info(f"Fetched {len(all_records)} settlements")
            self.metrics["settlements"] += len(all_records)
            return all_records

        except requests.RequestException as e:
            logger.error(f"Error fetching settlements: {e}")
            self.metrics["errors"] += 1
            return None

    def records_to_parquet(
        self, records: List[Dict[str, Any]], data_type: str
    ) -> Optional[Path]:
        """
        Convert records to Parquet format.

        Args:
            records: List of records
            data_type: Type of data (rides, authorizations, settlements)

        Returns:
            Path to Parquet file, or None if failed
        """
        try:
            if not records:
                logger.warning(f"No records to convert for {data_type}")
                return None

            df = pd.DataFrame(records)

            # Normalize datetime columns
            for col in df.columns:
                if "date" in col.lower() or "time" in col.lower():
                    try:
                        df[col] = pd.to_datetime(df[col])
                    except Exception:
                        pass

            # Add metadata
            df["_load_ts"] = pd.Timestamp.now()
            df["_data_type"] = data_type

            # Save to temporary Parquet
            temp_dir = Path(tempfile.gettempdir())
            parquet_path = temp_dir / f"{data_type}_{datetime.now().strftime('%Y%m%d_%H%M%S')}.parquet"

            df.to_parquet(parquet_path, index=False, compression="snappy")

            logger.info(
                f"Converted {len(df)} records to Parquet: {parquet_path.stat().st_size} bytes"
            )
            return parquet_path

        except Exception as e:
            logger.error(f"Error converting {data_type} to Parquet: {e}")
            return None

    def upload_to_s3(self, parquet_path: Path, data_type: str) -> Optional[str]:
        """
        Upload Parquet file to S3.

        Args:
            parquet_path: Path to Parquet file
            data_type: Type of data

        Returns:
            S3 object key, or None if failed
        """
        try:
            today = datetime.now().strftime("%Y-%m-%d")
            s3_key = f"{S3_PREFIX}/type={data_type}/dt={today}/{data_type}.parquet"

            logger.info(f"Uploading to s3://{S3_BUCKET}/{s3_key}")

            with open(parquet_path, "rb") as f:
                self.s3_client.upload_fileobj(
                    f,
                    S3_BUCKET,
                    s3_key,
                    ExtraArgs={
                        "ContentType": "application/octet-stream",
                        "Metadata": {
                            "data_type": data_type,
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

    def process_data_type(self, data_type: str) -> bool:
        """
        Process a single data type end-to-end.

        Args:
            data_type: Type of data (rides, authorizations, settlements)

        Returns:
            True if successful, False otherwise
        """
        parquet_path = None

        try:
            logger.info(f"Processing {data_type}")

            # Fetch
            if data_type == "rides":
                records = self.get_rides()
            elif data_type == "authorizations":
                records = self.get_authorizations()
            elif data_type == "settlements":
                records = self.get_settlements()
            else:
                logger.error(f"Unknown data type: {data_type}")
                return False

            if not records:
                logger.warning(f"No records fetched for {data_type}")
                return False

            # Convert to Parquet
            parquet_path = self.records_to_parquet(records, data_type)
            if not parquet_path:
                return False

            # Upload to S3
            self.upload_to_s3(parquet_path, data_type)

            logger.info(f"Successfully processed {data_type}")
            return True

        except Exception as e:
            logger.error(f"Error processing {data_type}: {e}")
            logger.error(traceback.format_exc())
            self.metrics["errors"] += 1
            return False

        finally:
            if parquet_path and parquet_path.exists():
                parquet_path.unlink()

    def run(self) -> None:
        """Run the Littlepay ETL."""
        try:
            logger.info("Starting Littlepay ETL")

            # Authenticate
            if not self.authenticate():
                raise Exception("Authentication failed")

            # Process each data type
            for data_type in DATA_TYPES:
                self.process_data_type(data_type)

            logger.info(f"ETL metrics: {json.dumps(self.metrics)}")

        except Exception as e:
            logger.error(f"Fatal error in Littlepay ETL: {e}")
            logger.error(traceback.format_exc())
            raise


def main():
    """Entry point."""
    etl = LittlepayETL()
    etl.run()


if __name__ == "__main__":
    main()
