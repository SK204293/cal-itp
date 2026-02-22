#!/bin/bash
set -euo pipefail

# Bootstrap AWS Infrastructure
# Creates S3 state bucket, DynamoDB lock table, IAM bootstrap role
# Usage: ./01_bootstrap_aws.sh <environment> <aws_region> <aws_profile>

ENVIRONMENT="${1:-dev}"
AWS_REGION="${2:-us-west-2}"
AWS_PROFILE="${3:-default}"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# Logging
log_info() { echo "[INFO] $1"; }
log_error() { echo "[ERROR] $1" >&2; }

# Set AWS CLI parameters
export AWS_DEFAULT_REGION="$AWS_REGION"
AWS_CLI="aws --profile $AWS_PROFILE --region $AWS_REGION"

log_info "=== Cal-ITP AWS Bootstrap ==="
log_info "Environment: $ENVIRONMENT"
log_info "Region: $AWS_REGION"
log_info "Profile: $AWS_PROFILE"

# Get AWS account ID
log_info "Fetching AWS account ID..."
AWS_ACCOUNT_ID=$($AWS_CLI sts get-caller-identity --query 'Account' --output text)
log_info "Account ID: $AWS_ACCOUNT_ID"

# Create S3 bucket for Terraform state
TERRAFORM_STATE_BUCKET="calitp-terraform-state-${AWS_ACCOUNT_ID}-${AWS_REGION}"
log_info "Creating S3 bucket for Terraform state: $TERRAFORM_STATE_BUCKET"

if $AWS_CLI s3api head-bucket --bucket "$TERRAFORM_STATE_BUCKET" 2>/dev/null; then
    log_info "Bucket already exists: $TERRAFORM_STATE_BUCKET"
else
    $AWS_CLI s3api create-bucket \
        --bucket "$TERRAFORM_STATE_BUCKET" \
        --region "$AWS_REGION" \
        $([ "$AWS_REGION" != "us-east-1" ] && echo "--create-bucket-configuration LocationConstraint=$AWS_REGION" || echo "")

    log_info "Bucket created: $TERRAFORM_STATE_BUCKET"

    # Enable versioning
    $AWS_CLI s3api put-bucket-versioning \
        --bucket "$TERRAFORM_STATE_BUCKET" \
        --versioning-configuration Status=Enabled

    # Enable encryption
    $AWS_CLI s3api put-bucket-encryption \
        --bucket "$TERRAFORM_STATE_BUCKET" \
        --server-side-encryption-configuration '{
            "Rules": [
                {
                    "ApplyServerSideEncryptionByDefault": {
                        "SSEAlgorithm": "AES256"
                    }
                }
            ]
        }'

    # Block public access
    $AWS_CLI s3api put-public-access-block \
        --bucket "$TERRAFORM_STATE_BUCKET" \
        --public-access-block-configuration '{
            "BlockPublicAcls": true,
            "IgnorePublicAcls": true,
            "BlockPublicPolicy": true,
            "RestrictPublicBuckets": true
        }'

    log_info "S3 bucket configured with encryption and versioning"
fi

# Create DynamoDB lock table
LOCK_TABLE="calitp-terraform-locks-${ENVIRONMENT}"
log_info "Creating DynamoDB lock table: $LOCK_TABLE"

if $AWS_CLI dynamodb describe-table --table-name "$LOCK_TABLE" 2>/dev/null; then
    log_info "Lock table already exists: $LOCK_TABLE"
else
    $AWS_CLI dynamodb create-table \
        --table-name "$LOCK_TABLE" \
        --attribute-definitions AttributeName=LockID,AttributeType=S \
        --key-schema AttributeName=LockID,KeyType=HASH \
        --billing-mode PAY_PER_REQUEST \
        --tags Key=Environment,Value="$ENVIRONMENT" Key=Application,Value=CalITP

    log_info "Lock table created: $LOCK_TABLE"

    # Wait for table to be active
    log_info "Waiting for lock table to be active..."
    $AWS_CLI dynamodb wait table-exists --table-name "$LOCK_TABLE"
    log_info "Lock table is active"
fi

# Create IAM policy for Terraform
TERRAFORM_POLICY_NAME="calitp-terraform-policy-${ENVIRONMENT}"
log_info "Creating IAM policy for Terraform: $TERRAFORM_POLICY_NAME"

cat > /tmp/terraform-policy.json <<'EOF'
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Action": [
        "s3:ListBucket",
        "s3:GetBucketVersioning",
        "s3:GetObject",
        "s3:PutObject",
        "s3:DeleteObject"
      ],
      "Resource": [
        "arn:aws:s3:::calitp-terraform-state-*",
        "arn:aws:s3:::calitp-terraform-state-*/*"
      ]
    },
    {
      "Effect": "Allow",
      "Action": [
        "dynamodb:PutItem",
        "dynamodb:GetItem",
        "dynamodb:DeleteItem"
      ],
      "Resource": "arn:aws:dynamodb:*:*:table/calitp-terraform-locks-*"
    },
    {
      "Effect": "Allow",
      "Action": [
        "iam:CreateRole",
        "iam:DeleteRole",
        "iam:GetRole",
        "iam:UpdateAssumeRolePolicy",
        "iam:PutRolePolicy",
        "iam:DeleteRolePolicy",
        "iam:CreatePolicy",
        "iam:DeletePolicy",
        "iam:AttachRolePolicy",
        "iam:DetachRolePolicy",
        "iam:CreateInstanceProfile",
        "iam:DeleteInstanceProfile",
        "iam:AddRoleToInstanceProfile",
        "iam:RemoveRoleFromInstanceProfile",
        "iam:PassRole"
      ],
      "Resource": "arn:aws:iam::*"
    },
    {
      "Effect": "Allow",
      "Action": [
        "ec2:*",
        "rds:*",
        "kinesis:*",
        "s3:*",
        "logs:*",
        "cloudwatch:*",
        "secretsmanager:*"
      ],
      "Resource": "*"
    }
  ]
}
EOF

if $AWS_CLI iam get-policy --policy-arn "arn:aws:iam::${AWS_ACCOUNT_ID}:policy/${TERRAFORM_POLICY_NAME}" 2>/dev/null; then
    log_info "IAM policy already exists: $TERRAFORM_POLICY_NAME"
else
    $AWS_CLI iam create-policy \
        --policy-name "$TERRAFORM_POLICY_NAME" \
        --policy-document file:///tmp/terraform-policy.json \
        --tags Key=Environment,Value="$ENVIRONMENT" Key=Application,Value=CalITP

    log_info "IAM policy created: $TERRAFORM_POLICY_NAME"
fi

# Create S3 buckets for data pipeline
DATA_BUCKET="calitp-data-${ENVIRONMENT}-${AWS_ACCOUNT_ID}"
log_info "Creating S3 bucket for data: $DATA_BUCKET"

if $AWS_CLI s3api head-bucket --bucket "$DATA_BUCKET" 2>/dev/null; then
    log_info "Data bucket already exists: $DATA_BUCKET"
else
    $AWS_CLI s3api create-bucket \
        --bucket "$DATA_BUCKET" \
        --region "$AWS_REGION" \
        $([ "$AWS_REGION" != "us-east-1" ] && echo "--create-bucket-configuration LocationConstraint=$AWS_REGION" || echo "")

    # Enable versioning
    $AWS_CLI s3api put-bucket-versioning \
        --bucket "$DATA_BUCKET" \
        --versioning-configuration Status=Enabled

    log_info "Data bucket created: $DATA_BUCKET"
fi

# Create CloudWatch log groups
log_info "Creating CloudWatch log groups..."
for service in gtfs-downloader airtable-extractor dbt-runner gtfs-rt-producer payments-etl; do
    log_group="/ecs/calitp-${service}"
    $AWS_CLI logs create-log-group --log-group-name "$log_group" 2>/dev/null || true
    $AWS_CLI logs put-retention-policy --log-group-name "$log_group" --retention-in-days 30
    log_info "Log group configured: $log_group"
done

# Create ECR repositories
log_info "Creating ECR repositories..."
for service in gtfs-downloader airtable-extractor dbt-runner gtfs-rt-producer payments-etl; do
    repo_name="calitp-${service}"
    if $AWS_CLI ecr describe-repositories --repository-names "$repo_name" 2>/dev/null; then
        log_info "ECR repository already exists: $repo_name"
    else
        $AWS_CLI ecr create-repository \
            --repository-name "$repo_name" \
            --encryption-configuration encryptionType=AES \
            --tags Key=Application,Value=CalITP Key=Service,Value="$service"

        log_info "ECR repository created: $repo_name"
    fi
done

# Output summary
log_info "=== Bootstrap Complete ==="
echo ""
echo "Created resources:"
echo "  S3 State Bucket: $TERRAFORM_STATE_BUCKET"
echo "  DynamoDB Lock Table: $LOCK_TABLE"
echo "  IAM Policy: $TERRAFORM_POLICY_NAME"
echo "  Data Bucket: $DATA_BUCKET"
echo ""
echo "Next steps:"
echo "  1. Update terraform/environments/${ENVIRONMENT}.tfvars with AWS account ID"
echo "  2. Run: cd terraform && terraform init"
echo "  3. Run: terraform plan -var-file=environments/${ENVIRONMENT}.tfvars"
echo ""
