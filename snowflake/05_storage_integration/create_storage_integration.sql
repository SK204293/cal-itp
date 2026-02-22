/*==============================================================================
  Cal-ITP Snowflake Storage Integration Setup

  Purpose: Configure S3 storage integration for Snowpipe and external stages
  Integrations:
    - S3_CALITP_INTEGRATION: Main Cal-ITP S3 bucket access

  Prerequisites:
    - S3 bucket created (s3://calitp-data-staged/)
    - IAM role created with S3 access policy
    - Execute after 04_roles/create_roles.sql

  Author: Cal-ITP Data Infrastructure Team
  Created: 2026-02-21
  Last Modified: 2026-02-21

  References:
    - Snowflake Storage Integration: https://docs.snowflake.com/en/sql-reference/sql/create-storage-integration.html
    - S3 Setup: https://docs.snowflake.com/en/user-guide/data-load-s3-setup.html
==============================================================================*/

USE ROLE ACCOUNTADMIN;
USE DATABASE CALITP_PROD;

-- ============================================================================
-- S3 Storage Integration Configuration
-- ============================================================================
-- This integration allows Snowflake to read/write to the Cal-ITP data staging
-- S3 bucket. The storage integration requires an IAM role in AWS with appropriate
-- S3 permissions.
--
-- Required AWS Setup:
--   1. Create S3 bucket: s3://calitp-data-staged/
--   2. Create IAM role with policy:
--      {
--        "Version": "2012-10-17",
--        "Statement": [
--          {
--            "Effect": "Allow",
--            "Principal": {
--              "AWS": "arn:aws:iam::SNOWFLAKE_ACCOUNT_ID:root"
--            },
--            "Action": "sts:AssumeRole",
--            "Condition": {
--              "StringEquals": {
--                "sts:ExternalId": "[INTEGRATION_EXTERNAL_ID]"
--              }
--            }
--          }
--        ]
--      }
--   3. Attach S3 bucket policy:
--      {
--        "Version": "2012-10-17",
--        "Statement": [
--          {
--            "Effect": "Allow",
--            "Action": [
--              "s3:GetObject",
--              "s3:GetObjectVersion",
--              "s3:ListBucket",
--              "s3:GetBucketVersioning"
--            ],
--            "Resource": [
--              "arn:aws:s3:::calitp-data-staged",
--              "arn:aws:s3:::calitp-data-staged/*"
--            ]
--          }
--        ]
--      }
--
-- After creation, retrieve the STORAGE_AWS_IAM_USER_ARN and STORAGE_AWS_EXTERNAL_ID
-- and update the AWS IAM role trust relationship.

CREATE STORAGE INTEGRATION IF NOT EXISTS S3_CALITP_INTEGRATION
    TYPE = EXTERNAL_STAGE
    STORAGE_PROVIDER = S3
    ENABLED = TRUE
    STORAGE_AWS_ROLE_ARN = 'arn:aws:iam::ACCOUNT_ID:role/snowflake-calitp-role'
    STORAGE_ALLOWED_LOCATIONS = (
        's3://calitp-data-staged/',
        's3://calitp-data-staged/gtfs_schedule/',
        's3://calitp-data-staged/gtfs_rt/',
        's3://calitp-data-staged/airtable/',
        's3://calitp-data-staged/payments/',
        's3://calitp-data-staged/transit_database/',
        's3://calitp-data-staged/elavon/',
        's3://calitp-data-staged/benefits/'
    )
    COMMENT = 'Cal-ITP S3 storage integration for Snowpipe and external stages
              Provides read/write access to calitp-data-staged bucket.
              Used by all data ingestion pipelines and stage definitions.';

-- ============================================================================
-- Grant Storage Integration Access
-- ============================================================================
GRANT USAGE ON INTEGRATION S3_CALITP_INTEGRATION TO ROLE DATA_ENGINEER;
GRANT USAGE ON INTEGRATION S3_CALITP_INTEGRATION TO ROLE DBT_PROD_ROLE;
GRANT USAGE ON INTEGRATION S3_CALITP_INTEGRATION TO ROLE AIRFLOW_ROLE;
GRANT USAGE ON INTEGRATION S3_CALITP_INTEGRATION TO ROLE CALITP_ADMIN;

-- ============================================================================
-- Display Integration Configuration
-- ============================================================================
-- Run these commands to get the AWS IAM information needed to complete
-- the AWS IAM role setup:
--
-- DESC STORAGE INTEGRATION S3_CALITP_INTEGRATION;
--
-- This will display:
--   - STORAGE_AWS_IAM_USER_ARN: ARN to trust in AWS
--   - STORAGE_AWS_EXTERNAL_ID: External ID for trust condition
--
-- Copy these values and update the AWS IAM role trust policy.

-- ============================================================================
-- Summary
-- ============================================================================
-- Created storage integration:
--   S3_CALITP_INTEGRATION - S3 bucket access for Snowpipe and stages
--
-- Allowed S3 locations:
--   - s3://calitp-data-staged/
--   - s3://calitp-data-staged/gtfs_schedule/
--   - s3://calitp-data-staged/gtfs_rt/
--   - s3://calitp-data-staged/airtable/
--   - s3://calitp-data-staged/payments/
--   - s3://calitp-data-staged/transit_database/
--   - s3://calitp-data-staged/elavon/
--   - s3://calitp-data-staged/benefits/
--
-- Granted to roles: DATA_ENGINEER, DBT_PROD_ROLE, AIRFLOW_ROLE, CALITP_ADMIN
--
-- Next steps:
--   1. Complete AWS IAM role setup (see instructions above)
--   2. Run 06_file_formats/create_file_formats.sql
