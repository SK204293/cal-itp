#!/bin/bash
set -euo pipefail

# Deploy Airflow DAGs to AWS MWAA
# Uploads DAGs and requirements to MWAA S3 bucket
# Usage: ./05_deploy_airflow.sh <environment> <aws_region>

ENVIRONMENT="${1:-dev}"
AWS_REGION="${2:-us-west-2}"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
AIRFLOW_DIR="${PROJECT_ROOT}/airflow"

log_info() { echo "[INFO] $1"; }
log_error() { echo "[ERROR] $1" >&2; }

log_info "=== Airflow Deployment ==="
log_info "Environment: $ENVIRONMENT"
log_info "Region: $AWS_REGION"

# Validate airflow directory
if [ ! -d "$AIRFLOW_DIR" ]; then
    log_error "Airflow directory not found: $AIRFLOW_DIR"
    exit 1
fi

# Check for AWS CLI
if ! command -v aws &> /dev/null; then
    log_error "AWS CLI not found. Please install AWS CLI v2."
    exit 1
fi

# Get MWAA environment details
log_info "Fetching MWAA environment details..."
MWAA_ENV_NAME="calitp-${ENVIRONMENT}"
DAG_S3_PATH=$(aws mwaa get-environment \
    --name "$MWAA_ENV_NAME" \
    --region "$AWS_REGION" \
    --query 'Environment.DagS3Path' \
    --output text 2>/dev/null || echo "")

if [ -z "$DAG_S3_PATH" ]; then
    log_error "MWAA environment not found: $MWAA_ENV_NAME"
    log_error "Create MWAA environment first with Terraform"
    exit 1
fi

log_info "MWAA DAG S3 path: $DAG_S3_PATH"

# Extract bucket and prefix
S3_BUCKET=$(echo "$DAG_S3_PATH" | cut -d'/' -f1)
S3_PREFIX=$(echo "$DAG_S3_PATH" | cut -d'/' -f2-)

log_info "S3 Bucket: $S3_BUCKET"
log_info "S3 Prefix: $S3_PREFIX"

# Upload DAGs
log_info "Uploading DAG files..."
if [ -d "$AIRFLOW_DIR/dags" ]; then
    aws s3 sync "$AIRFLOW_DIR/dags/" \
        "s3://${S3_BUCKET}/${S3_PREFIX}/dags/" \
        --region "$AWS_REGION" \
        --delete \
        --exclude "*.pyc" \
        --exclude "__pycache__/*"

    log_info "DAGs uploaded to S3"
else
    log_error "DAGs directory not found: $AIRFLOW_DIR/dags"
    exit 1
fi

# Upload plugins
if [ -d "$AIRFLOW_DIR/plugins" ]; then
    log_info "Uploading plugin files..."
    aws s3 sync "$AIRFLOW_DIR/plugins/" \
        "s3://${S3_BUCKET}/${S3_PREFIX}/plugins/" \
        --region "$AWS_REGION" \
        --delete \
        --exclude "*.pyc" \
        --exclude "__pycache__/*"

    log_info "Plugins uploaded to S3"
fi

# Upload requirements
if [ -f "$AIRFLOW_DIR/requirements.txt" ]; then
    log_info "Uploading requirements.txt..."
    aws s3 cp "$AIRFLOW_DIR/requirements.txt" \
        "s3://${S3_BUCKET}/${S3_PREFIX}/requirements.txt" \
        --region "$AWS_REGION"

    log_info "Requirements uploaded to S3"
else
    log_info "requirements.txt not found, skipping"
fi

# Upload config
if [ -f "$AIRFLOW_DIR/airflow.cfg" ]; then
    log_info "Uploading airflow.cfg..."
    aws s3 cp "$AIRFLOW_DIR/airflow.cfg" \
        "s3://${S3_BUCKET}/${S3_PREFIX}/airflow.cfg" \
        --region "$AWS_REGION"

    log_info "Config uploaded to S3"
fi

# List uploaded files
log_info "Verifying uploaded files..."
aws s3 ls "s3://${S3_BUCKET}/${S3_PREFIX}/" \
    --region "$AWS_REGION" \
    --recursive

# Validate DAG syntax
if command -v python3 &> /dev/null; then
    log_info "Validating DAG syntax..."
    for dag_file in "$AIRFLOW_DIR/dags"/*.py; do
        if [ -f "$dag_file" ]; then
            log_info "Checking: $(basename $dag_file)"
            python3 -m py_compile "$dag_file" || {
                log_error "Syntax error in $(basename $dag_file)"
                exit 1
            }
        fi
    done
    log_info "All DAG files validated"
fi

# Restart MWAA environment
log_info "Restarting MWAA environment to apply changes..."
aws mwaa create-cli-token \
    --name "$MWAA_ENV_NAME" \
    --region "$AWS_REGION" > /dev/null || {
    log_error "Failed to restart MWAA environment"
    exit 1
}

log_info "MWAA environment restarted"

log_info "=== Airflow Deployment Complete ==="
echo ""
echo "Deployed to MWAA:"
echo "  Environment: $MWAA_ENV_NAME"
echo "  Region: $AWS_REGION"
echo "  S3 Location: s3://${S3_BUCKET}/${S3_PREFIX}/"
echo ""
echo "Next steps:"
echo "  1. Access MWAA Web UI: aws mwaa create-web-login-token --name $MWAA_ENV_NAME"
echo "  2. Check DAG parsing in UI"
echo "  3. Enable and trigger DAGs as needed"
echo "  4. Monitor DAG runs and task logs"
echo ""
echo "Common MWAA commands:"
echo "  # View DAG parsing logs:"
echo "  aws logs tail /aws/mwaa/$MWAA_ENV_NAME/dag-processing-logs --follow"
echo ""
echo "  # Execute Airflow CLI command:"
echo "  aws mwaa create-cli-token --name $MWAA_ENV_NAME | jq -r '.CliToken' | xargs -I {} aws mwaa raw-cli --name $MWAA_ENV_NAME --request {} dags list"
echo ""
