#!/usr/bin/env python3
"""
GTFS Schedule Data Downloader

Downloads GTFS schedule feeds from configured sources, validates them,
converts to Parquet format, and uploads to S3 for ingestion into Snowflake.
"""

import logging
import os
import tempfile
import zipfile
from datetime import datetime
from pathlib import Path
from typing import Dict, List, Optional, Tuple
import json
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
SNOWFLAKE_ACCOUNT = os.getenv("SNOWFLAKE_ACCOUNT")
SNOWFLAKE_USER = os.getenv("SNOWFLAKE_USER")
SNOWFLAKE_PASSWORD = os.getenv("SNOWFLAKE_PASSWORD")
SNOWFLAKE_WAREHOUSE = os.getenv("SNOWFLAKE_WAREHOUSE", "COMPUTE_WH")
SNOWFLAKE_DATABASE = os.getenv("SNOWFLAKE_DATABASE", "RAW")
SNOWFLAKE_SCHEMA = os.getenv("SNOWFLAKE_SCHEMA", "GTFS_SCHEDULE")

S3_BUCKET = os.getenv("S3_BUCKET", "calitp-data-staged")
S3_PREFIX = os.getenv("S3_PREFIX", "gtfs_schedule")
REGION = os.getenv("AWS_REGION", "us-west-2")

# GTFS Schedule files to process
GTFS_FILES = [
    "agency.txt",
    "stops.txt",
    "routes.txt",
    "trips.txt",
    "stop_times.txt",
    "calendar.txt",
    "calendar_dates.txt",
    "fare_rules.txt",
    "fare_attributes.txt",
    "transfers.txt",
    "pathways.txt",
    "levels.txt",
]


class GTFSDownloader:
    """Download and process GTFS feeds."""

    def __init__(self):
        """Initialize the GTFS downloader."""
        self.s3_client = boto3.client("s3", region_name=REGION)
        self.session = requests.Session()
        self.metrics = {
            "feeds_processed": 0,
            "feeds_failed": 0,
            "files_converted": 0,
            "files_failed": 0,
            "bytes_uploaded": 0,
        }

    def get_feed_urls_from_snowflake(self) -> List[Dict[str, str]]:
        """
        Fetch active GTFS feed URLs from Snowflake.

        Returns:
            List of dicts with 'feed_key' and 'feed_url' keys
        """
        try:
            # For now, return sample feeds. In production, query Snowflake
            # Using snowflake-connector-python for actual implementation
            sample_feeds = [
                {
                    "feed_key": "ac-transit",
                    "feed_url": "https://api.511.org/transit-data/gtfs-schedule/ac-transit",
                    "feed_name": "AC Transit",
                },
                {
                    "feed_key": "bart",
                    "feed_url": "https://api.511.org/transit-data/gtfs-schedule/bart",
                    "feed_name": "BART",
                },
            ]
            logger.info(f"Retrieved {len(sample_feeds)} feed URLs")
            return sample_feeds
        except Exception as e:
            logger.error(f"Error fetching feed URLs from Snowflake: {e}")
            raise

    def download_gtfs_zip(self, feed_url: str, feed_key: str) -> Optional[Path]:
        """
        Download a GTFS ZIP file.

        Args:
            feed_url: URL to download from
            feed_key: Unique identifier for the feed

        Returns:
            Path to downloaded ZIP file, or None if failed
        """
        try:
            logger.info(f"Downloading GTFS feed: {feed_key} from {feed_url}")

            response = self.session.get(feed_url, timeout=300)
            response.raise_for_status()

            # Save to temporary file
            temp_dir = Path(tempfile.gettempdir())
            zip_path = temp_dir / f"{feed_key}_{datetime.now().strftime('%Y%m%d_%H%M%S')}.zip"

            with open(zip_path, "wb") as f:
                f.write(response.content)

            logger.info(f"Downloaded {zip_path.stat().st_size} bytes for {feed_key}")
            return zip_path

        except requests.RequestException as e:
            logger.error(f"Error downloading GTFS feed {feed_key}: {e}")
            self.metrics["feeds_failed"] += 1
            return None

    def extract_and_validate_gtfs(self, zip_path: Path) -> Optional[Path]:
        """
        Extract GTFS ZIP and validate required files.

        Args:
            zip_path: Path to GTFS ZIP file

        Returns:
            Path to extraction directory, or None if invalid
        """
        try:
            extract_dir = Path(tempfile.gettempdir()) / f"gtfs_{datetime.now().strftime('%s')}"
            extract_dir.mkdir(parents=True, exist_ok=True)

            with zipfile.ZipFile(zip_path, "r") as zip_ref:
                zip_ref.extractall(extract_dir)

            # Validate required files
            required_files = ["agency.txt", "stops.txt", "routes.txt", "trips.txt", "stop_times.txt"]
            extracted_files = list(extract_dir.glob("*.txt"))
            extracted_names = {f.name for f in extracted_files}

            missing_files = set(required_files) - extracted_names
            if missing_files:
                logger.warning(f"Missing required GTFS files: {missing_files}")

            logger.info(f"Extracted {len(extracted_files)} files to {extract_dir}")
            return extract_dir

        except zipfile.BadZipFile as e:
            logger.error(f"Invalid ZIP file {zip_path}: {e}")
            return None
        except Exception as e:
            logger.error(f"Error extracting GTFS: {e}")
            return None

    def convert_txt_to_parquet(
        self, txt_path: Path, table_name: str
    ) -> Optional[Path]:
        """
        Convert GTFS text file to Parquet format.

        Args:
            txt_path: Path to .txt file
            table_name: Name of the table (e.g., 'stops', 'routes')

        Returns:
            Path to Parquet file, or None if failed
        """
        try:
            logger.info(f"Converting {table_name} to Parquet")

            # Read CSV with appropriate dtypes
            dtype_map = {
                "stops": {
                    "stop_id": str,
                    "stop_code": str,
                    "stop_name": str,
                    "stop_desc": str,
                    "stop_lat": float,
                    "stop_lon": float,
                },
                "routes": {
                    "route_id": str,
                    "agency_id": str,
                    "route_short_name": str,
                    "route_long_name": str,
                    "route_type": str,
                },
                "trips": {
                    "route_id": str,
                    "service_id": str,
                    "trip_id": str,
                    "trip_headsign": str,
                    "direction_id": str,
                },
                "stop_times": {
                    "trip_id": str,
                    "arrival_time": str,
                    "departure_time": str,
                    "stop_id": str,
                    "stop_sequence": str,
                },
            }

            df = pd.read_csv(txt_path, dtype=dtype_map.get(table_name))

            # Add metadata columns
            df["_load_ts"] = pd.Timestamp.now()
            df["_file_name"] = txt_path.name

            # Convert to Parquet
            parquet_path = txt_path.with_suffix(".parquet")
            df.to_parquet(parquet_path, index=False, compression="snappy")

            logger.info(
                f"Converted {table_name}: {len(df)} rows to {parquet_path.stat().st_size} bytes"
            )
            self.metrics["files_converted"] += 1
            return parquet_path

        except Exception as e:
            logger.error(f"Error converting {table_name} to Parquet: {e}")
            self.metrics["files_failed"] += 1
            return None

    def upload_to_s3(
        self, parquet_path: Path, feed_key: str, table_name: str
    ) -> Optional[str]:
        """
        Upload Parquet file to S3 with proper partitioning.

        Args:
            parquet_path: Path to Parquet file
            feed_key: Feed identifier
            table_name: Table name

        Returns:
            S3 object key, or None if failed
        """
        try:
            # Create S3 key with date partitioning
            today = datetime.now().strftime("%Y-%m-%d")
            s3_key = f"{S3_PREFIX}/feed_key={feed_key}/dt={today}/{table_name}.parquet"

            logger.info(f"Uploading to s3://{S3_BUCKET}/{s3_key}")

            with open(parquet_path, "rb") as f:
                self.s3_client.upload_fileobj(
                    f,
                    S3_BUCKET,
                    s3_key,
                    ExtraArgs={
                        "ContentType": "application/octet-stream",
                        "Metadata": {
                            "feed_key": feed_key,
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

    def process_feed(self, feed_key: str, feed_url: str) -> bool:
        """
        Process a single GTFS feed end-to-end.

        Args:
            feed_key: Feed identifier
            feed_url: URL to download from

        Returns:
            True if successful, False otherwise
        """
        zip_path = None
        extract_dir = None

        try:
            # Download
            zip_path = self.download_gtfs_zip(feed_url, feed_key)
            if not zip_path:
                return False

            # Extract
            extract_dir = self.extract_and_validate_gtfs(zip_path)
            if not extract_dir:
                return False

            # Convert and upload each file
            for gtfs_file in GTFS_FILES:
                file_path = extract_dir / gtfs_file
                if not file_path.exists():
                    logger.debug(f"Optional file not found: {gtfs_file}")
                    continue

                table_name = gtfs_file.replace(".txt", "")
                parquet_path = self.convert_txt_to_parquet(file_path, table_name)

                if parquet_path:
                    self.upload_to_s3(parquet_path, feed_key, table_name)

            self.metrics["feeds_processed"] += 1
            logger.info(f"Successfully processed feed: {feed_key}")
            return True

        except Exception as e:
            logger.error(f"Error processing feed {feed_key}: {e}")
            logger.error(traceback.format_exc())
            self.metrics["feeds_failed"] += 1
            return False

        finally:
            # Cleanup
            if zip_path and zip_path.exists():
                zip_path.unlink()
            if extract_dir and extract_dir.exists():
                import shutil
                shutil.rmtree(extract_dir, ignore_errors=True)

    def run(self) -> None:
        """Run the GTFS downloader."""
        try:
            logger.info("Starting GTFS downloader")

            feeds = self.get_feed_urls_from_snowflake()
            logger.info(f"Processing {len(feeds)} feeds")

            for feed in feeds:
                self.process_feed(feed["feed_key"], feed["feed_url"])

            # Log final metrics
            logger.info(f"Download metrics: {json.dumps(self.metrics)}")

        except Exception as e:
            logger.error(f"Fatal error in GTFS downloader: {e}")
            logger.error(traceback.format_exc())
            raise


def main():
    """Entry point."""
    downloader = GTFSDownloader()
    downloader.run()


if __name__ == "__main__":
    main()
