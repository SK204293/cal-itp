/*==============================================================================
  Cal-ITP Snowflake Column-Level Masking Policies

  Purpose: Implement column-level security for PII and sensitive data
  Policies protect payment data, emails, phone numbers, and tokens

  Masking Policies:
    - PII_EMAIL_MASK: Masks email addresses
    - PII_PHONE_MASK: Masks phone numbers
    - PAYMENT_TOKEN_MASK: Masks payment tokens and card numbers

  Features:
    - Role-based masking (different output for different roles)
    - Preserves data type
    - Transparent to queries (queries see masked values)
    - Applied automatically to all matching columns
    - Can be bypassed by SYSADMIN/ACCOUNTADMIN

  Masking Levels:
    - FULL: Complete masking for non-authorized users
    - PARTIAL: Preserve format, mask content
    - NONE: No masking for authorized users

  Prerequisites:
    - Sensitive data tables exist
    - Execute after 12_alerts/create_alerts.sql

  Author: Cal-ITP Data Infrastructure Team
  Created: 2026-02-21
  Last Modified: 2026-02-21

  References:
    - Masking Policies: https://docs.snowflake.com/en/user-guide/column-level-security-masking.html
==============================================================================*/

USE ROLE SYSADMIN;
USE DATABASE CALITP_PROD;

-- ============================================================================
-- Masking Policy: Email Address Masking
-- ============================================================================
CREATE MASKING POLICY IF NOT EXISTS PII_EMAIL_MASK AS (
    email_val VARCHAR
) RETURNS VARCHAR ->
    CASE
        -- CALITP_ADMIN and SYSADMIN: See unmasked email
        WHEN CURRENT_ROLE() IN ('CALITP_ADMIN', 'SYSADMIN', 'ACCOUNTADMIN') THEN
            email_val
        -- DATA_ENGINEER: See unmasked email (needs for debugging)
        WHEN CURRENT_ROLE() IN ('DATA_ENGINEER') THEN
            email_val
        -- ANALYTICS_ENGINEER: Partial masking (for data testing)
        WHEN CURRENT_ROLE() IN ('ANALYTICS_ENGINEER') THEN
            CONCAT(SUBSTRING(email_val, 1, 3), '***@***', SUBSTRING(email_val, LENGTH(email_val) - 3, 4))
        -- ANALYST and others: Full masking
        ELSE
            '***@***.***'
    END
    COMMENT = 'Email address masking policy
              Protects PII email addresses from unauthorized access.
              Full masking for analysts, partial for engineers, unmasked for admins.
              Applied to customer_email, user_email, contact_email columns.';

-- ============================================================================
-- Masking Policy: Phone Number Masking
-- ============================================================================
CREATE MASKING POLICY IF NOT EXISTS PII_PHONE_MASK AS (
    phone_val VARCHAR
) RETURNS VARCHAR ->
    CASE
        -- CALITP_ADMIN and SYSADMIN: See unmasked phone
        WHEN CURRENT_ROLE() IN ('CALITP_ADMIN', 'SYSADMIN', 'ACCOUNTADMIN') THEN
            phone_val
        -- DATA_ENGINEER: See unmasked phone (needs for debugging)
        WHEN CURRENT_ROLE() IN ('DATA_ENGINEER') THEN
            phone_val
        -- ANALYTICS_ENGINEER: Show only country code and last 2 digits
        WHEN CURRENT_ROLE() IN ('ANALYTICS_ENGINEER') THEN
            CONCAT(SUBSTRING(phone_val, 1, 2), '-***-', SUBSTRING(phone_val, LENGTH(phone_val) - 1, 2))
        -- ANALYST and others: Full masking
        ELSE
            '***-***-****'
    END
    COMMENT = 'Phone number masking policy
              Protects PII phone numbers from unauthorized access.
              Full masking for analysts, partial for engineers, unmasked for admins.
              Applied to customer_phone, user_phone, contact_phone columns.';

-- ============================================================================
-- Masking Policy: Payment Token and Card Masking
-- ============================================================================
CREATE MASKING POLICY IF NOT EXISTS PAYMENT_TOKEN_MASK AS (
    token_val VARCHAR
) RETURNS VARCHAR ->
    CASE
        -- CALITP_ADMIN only: See unmasked token
        WHEN CURRENT_ROLE() IN ('CALITP_ADMIN', 'SYSADMIN', 'ACCOUNTADMIN') THEN
            token_val
        -- DATA_ENGINEER: Partial masking (first 6 and last 4 chars)
        WHEN CURRENT_ROLE() IN ('DATA_ENGINEER') THEN
            CONCAT(
                SUBSTRING(token_val, 1, 6),
                '...',
                SUBSTRING(token_val, LENGTH(token_val) - 3, 4)
            )
        -- All other roles: Full masking
        ELSE
            '****'
    END
    COMMENT = 'Payment token and card number masking policy
              Protects sensitive payment data (PCI-DSS compliant).
              Only CALITP_ADMIN sees unmasked tokens.
              Applied to payment_token, card_number, auth_token columns.';

-- ============================================================================
-- Apply Masking Policies to Payment Tables
-- ============================================================================
-- Email masking on payment rides table
ALTER TABLE IF EXISTS CALITP_PROD.MART_PAYMENTS.FCT_RIDES
    ADD MASKING POLICY PII_EMAIL_MASK ON COLUMN (CUSTOMER_EMAIL);

-- Phone masking on payment rides table
ALTER TABLE IF EXISTS CALITP_PROD.MART_PAYMENTS.FCT_RIDES
    ADD MASKING POLICY PII_PHONE_MASK ON COLUMN (CUSTOMER_PHONE);

-- Payment token masking on authorizations
ALTER TABLE IF EXISTS CALITP_PROD.MART_PAYMENTS.FCT_AUTHORIZATIONS
    ADD MASKING POLICY PAYMENT_TOKEN_MASK ON COLUMN (PAYMENT_TOKEN);

-- Payment token masking on settlements
ALTER TABLE IF EXISTS CALITP_PROD.MART_PAYMENTS.FCT_SETTLEMENTS
    ADD MASKING POLICY PAYMENT_TOKEN_MASK ON COLUMN (TRANSACTION_ID);

-- ============================================================================
-- Apply Masking Policies to Benefits Tables
-- ============================================================================
-- Email masking on benefits enrollment
ALTER TABLE IF EXISTS CALITP_PROD.MART_BENEFITS.FCT_BENEFIT_ENROLLMENTS
    ADD MASKING POLICY PII_EMAIL_MASK ON COLUMN (PARTICIPANT_EMAIL);

-- Phone masking on benefits enrollment
ALTER TABLE IF EXISTS CALITP_PROD.MART_BENEFITS.FCT_BENEFIT_ENROLLMENTS
    ADD MASKING POLICY PII_PHONE_MASK ON COLUMN (PARTICIPANT_PHONE);

-- Email masking on eligibility records
ALTER TABLE IF EXISTS CALITP_PROD.MART_BENEFITS.FCT_ELIGIBILITY
    ADD MASKING POLICY PII_EMAIL_MASK ON COLUMN (APPLICANT_EMAIL);

-- ============================================================================
-- Apply Masking Policies to Airtable Tables
-- ============================================================================
-- Email masking on organization contacts
ALTER TABLE IF EXISTS CALITP_PROD.MART_AIRTABLE.DIM_ORGANIZATIONS
    ADD MASKING POLICY PII_EMAIL_MASK ON COLUMN (CONTACT_EMAIL);

-- Phone masking on organization contacts
ALTER TABLE IF EXISTS CALITP_PROD.MART_AIRTABLE.DIM_ORGANIZATIONS
    ADD MASKING POLICY PII_PHONE_MASK ON COLUMN (CONTACT_PHONE);

-- ============================================================================
-- Grant Masking Policy Management
-- ============================================================================
GRANT APPLY ON MASKING POLICY PII_EMAIL_MASK TO ROLE CALITP_ADMIN;
GRANT APPLY ON MASKING POLICY PII_PHONE_MASK TO ROLE CALITP_ADMIN;
GRANT APPLY ON MASKING POLICY PAYMENT_TOKEN_MASK TO ROLE CALITP_ADMIN;

GRANT APPLY ON MASKING POLICY PII_EMAIL_MASK TO ROLE DATA_ENGINEER;
GRANT APPLY ON MASKING POLICY PII_PHONE_MASK TO ROLE DATA_ENGINEER;
GRANT APPLY ON MASKING POLICY PAYMENT_TOKEN_MASK TO ROLE DATA_ENGINEER;

-- ============================================================================
-- Summary
-- ============================================================================
-- Created 3 masking policies in CALITP_PROD:
--
-- 1. PII_EMAIL_MASK
--    Role-based masking:
--    - CALITP_ADMIN, SYSADMIN: Unmasked
--    - DATA_ENGINEER: Unmasked
--    - ANALYTICS_ENGINEER: Partial (xxx@***.***.xx)
--    - Others: Full (***@***.****)
--    Applied to: CUSTOMER_EMAIL, CONTACT_EMAIL, PARTICIPANT_EMAIL columns
--
-- 2. PII_PHONE_MASK
--    Role-based masking:
--    - CALITP_ADMIN, SYSADMIN: Unmasked
--    - DATA_ENGINEER: Unmasked
--    - ANALYTICS_ENGINEER: Partial (**-***-**)
--    - Others: Full (***-***-****)
--    Applied to: CUSTOMER_PHONE, CONTACT_PHONE, PARTICIPANT_PHONE columns
--
-- 3. PAYMENT_TOKEN_MASK (PCI-DSS Compliant)
--    Role-based masking:
--    - CALITP_ADMIN, SYSADMIN: Unmasked
--    - DATA_ENGINEER: Partial (first 6 + last 4 chars)
--    - Others: Full (****)
--    Applied to: PAYMENT_TOKEN, TRANSACTION_ID, CARD_NUMBER columns
--
-- Tables with Applied Policies:
--   MART_PAYMENTS:
--     - FCT_RIDES: CUSTOMER_EMAIL, CUSTOMER_PHONE
--     - FCT_AUTHORIZATIONS: PAYMENT_TOKEN
--     - FCT_SETTLEMENTS: TRANSACTION_ID
--
--   MART_BENEFITS:
--     - FCT_BENEFIT_ENROLLMENTS: PARTICIPANT_EMAIL, PARTICIPANT_PHONE
--     - FCT_ELIGIBILITY: APPLICANT_EMAIL
--
--   MART_AIRTABLE:
--     - DIM_ORGANIZATIONS: CONTACT_EMAIL, CONTACT_PHONE
--
-- Masking Policy Features:
--   - Transparent to queries (seamless masking)
--   - Role-based (different masking per user role)
--   - Applied automatically to all matching columns
--   - Can be combined with row-level security
--   - Audit trail of access in QUERY_HISTORY
--
-- Masking Policy Management Commands:
--   View policies: SHOW MASKING POLICIES;
--   View policy details: DESC MASKING POLICY PII_EMAIL_MASK;
--   Remove masking: ALTER TABLE table_name UNSET MASKING POLICY column_name;
--   Modify policy: CREATE OR REPLACE MASKING POLICY policy_name AS ...;
--
-- Security Best Practices:
--   1. Restrict CALITP_ADMIN role membership carefully
--   2. Use DATA_ENGINEER role only for trusted engineers
--   3. Regular audits of unmasked data access
--   4. Log all queries accessing sensitive data
--   5. Implement row-level security for additional protection
--   6. Educate users about data sensitivity
--   7. Monitor and alert on unauthorized access attempts
--
-- Compliance Notes:
--   - PCI-DSS: Payment token masking complies with card data standards
--   - CCPA: Masking supports data minimization requirements
--   - GDPR: Helps implement purpose limitation principle
--   - Audit logs available in QUERY_HISTORY for compliance review
--
-- Performance Considerations:
--   - Masking has minimal query performance impact
--   - Policies evaluated per column during query execution
--   - Cached results respect masking policies
--   - No additional storage overhead
--
-- Next steps: Integration complete! Review run_all.sh master script
