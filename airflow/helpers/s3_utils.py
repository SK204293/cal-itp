"""AWS S3 utility functions for Airflow DAGs."""

import logging
from typing import List, Optional
import boto3
import pandas as pd
from botocore.exceptions import ClientError

logger = logging.getLogger(__name__)

s3_client = boto3.client("s3", region_name="us-west-2")


def upload_parquet_to_s3(
    dataframe: pd.DataFrame,
    bucket: str,
    key: str,
    compression: str = "snappy",
) -> str:
    """
    Upload a pandas DataFrame as Parquet to S3.

    Args:
        dataframe (pd.DataFrame): DataFrame to upload
        bucket (str): S3 bucket name
        key (str): S3 object key (path)
        compression (str): Compression algorithm ('snappy', 'gzip', 'brotli', or None)

    Returns:
        str: S3 URI (s3://bucket/key)

    Raises:
        ClientError: If upload fails
    """
    try:
        parquet_buffer = dataframe.to_parquet(compression=compression, index=False)
        s3_client.put_object(
            Bucket=bucket,
            Key=key,
            Body=parquet_buffer,
            ContentType="application/octet-stream",
        )
        s3_uri = f"s3://{bucket}/{key}"
        logger.info(f"Successfully uploaded {len(dataframe)} rows to {s3_uri}")
        return s3_uri
    except ClientError as e:
        logger.error(f"Failed to upload to S3: {str(e)}")
        raise


def upload_file_to_s3(
    local_path: str,
    bucket: str,
    key: str,
    extra_args: Optional[dict] = None,
) -> str:
    """
    Upload a file to S3.

    Args:
        local_path (str): Local file path
        bucket (str): S3 bucket name
        key (str): S3 object key
        extra_args (Optional[dict]): Additional S3 put_object arguments

    Returns:
        str: S3 URI

    Raises:
        ClientError: If upload fails
    """
    try:
        extra_args = extra_args or {}
        with open(local_path, "rb") as f:
            s3_client.put_object(Bucket=bucket, Key=key, Body=f, **extra_args)
        s3_uri = f"s3://{bucket}/{key}"
        logger.info(f"Successfully uploaded file to {s3_uri}")
        return s3_uri
    except ClientError as e:
        logger.error(f"Failed to upload file to S3: {str(e)}")
        raise


def list_s3_files(
    bucket: str,
    prefix: str = "",
    max_keys: int = 1000,
) -> List[str]:
    """
    List objects in an S3 bucket with optional prefix.

    Args:
        bucket (str): S3 bucket name
        prefix (str): Object key prefix to filter
        max_keys (int): Maximum number of keys to return

    Returns:
        List[str]: List of S3 object keys

    Raises:
        ClientError: If listing fails
    """
    try:
        paginator = s3_client.get_paginator("list_objects_v2")
        pages = paginator.paginate(Bucket=bucket, Prefix=prefix)

        keys = []
        for page in pages:
            if "Contents" in page:
                for obj in page["Contents"]:
                    keys.append(obj["Key"])
                    if len(keys) >= max_keys:
                        break
            if len(keys) >= max_keys:
                break

        logger.info(f"Found {len(keys)} objects in s3://{bucket}/{prefix}")
        return keys[:max_keys]
    except ClientError as e:
        logger.error(f"Failed to list S3 objects: {str(e)}")
        raise


def download_file_from_s3(
    bucket: str,
    key: str,
    local_path: str,
) -> str:
    """
    Download a file from S3 to local filesystem.

    Args:
        bucket (str): S3 bucket name
        key (str): S3 object key
        local_path (str): Local destination path

    Returns:
        str: Local file path

    Raises:
        ClientError: If download fails
    """
    try:
        s3_client.download_file(bucket, key, local_path)
        logger.info(f"Downloaded s3://{bucket}/{key} to {local_path}")
        return local_path
    except ClientError as e:
        logger.error(f"Failed to download from S3: {str(e)}")
        raise


def cleanup_old_s3_files(
    bucket: str,
    prefix: str,
    days_retention: int = 30,
    dry_run: bool = True,
) -> int:
    """
    Delete S3 objects older than retention period.

    Args:
        bucket (str): S3 bucket name
        prefix (str): Object key prefix to filter
        days_retention (int): Retention period in days
        dry_run (bool): If True, only log what would be deleted

    Returns:
        int: Number of objects deleted (or would be deleted if dry_run=True)

    Raises:
        ClientError: If operation fails
    """
    from datetime import datetime, timedelta
    import pytz

    try:
        cutoff_date = datetime.now(pytz.UTC) - timedelta(days=days_retention)
        paginator = s3_client.get_paginator("list_objects_v2")
        pages = paginator.paginate(Bucket=bucket, Prefix=prefix)

        deleted_count = 0
        for page in pages:
            if "Contents" not in page:
                continue

            for obj in page["Contents"]:
                obj_date = obj["LastModified"]
                if obj_date < cutoff_date:
                    if not dry_run:
                        s3_client.delete_object(Bucket=bucket, Key=obj["Key"])
                    deleted_count += 1
                    logger.info(f"{'Would delete' if dry_run else 'Deleted'}: {obj['Key']} (modified {obj_date})")

        logger.info(f"Cleanup complete: {deleted_count} objects {'would be ' if dry_run else ''}deleted")
        return deleted_count
    except ClientError as e:
        logger.error(f"Failed to cleanup S3 objects: {str(e)}")
        raise


def get_s3_object_metadata(bucket: str, key: str) -> dict:
    """
    Get metadata for an S3 object.

    Args:
        bucket (str): S3 bucket name
        key (str): S3 object key

    Returns:
        dict: Object metadata (size, last_modified, content_type, etc.)

    Raises:
        ClientError: If metadata retrieval fails
    """
    try:
        response = s3_client.head_object(Bucket=bucket, Key=key)
        metadata = {
            "size_bytes": response["ContentLength"],
            "last_modified": response["LastModified"],
            "content_type": response.get("ContentType", "unknown"),
            "etag": response["ETag"],
        }
        logger.info(f"Object metadata for {key}: {metadata}")
        return metadata
    except ClientError as e:
        logger.error(f"Failed to get object metadata: {str(e)}")
        raise
