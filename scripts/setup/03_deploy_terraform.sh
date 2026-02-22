#!/bin/bash
set -euo pipefail

# Deploy Infrastructure with Terraform
# Initializes, validates, and applies Terraform configuration
# Usage: ./03_deploy_terraform.sh <environment> <aws_region> <action>

ENVIRONMENT="${1:-dev}"
AWS_REGION="${2:-us-west-2}"
ACTION="${3:-plan}"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
TERRAFORM_DIR="${PROJECT_ROOT}/terraform"

log_info() { echo "[INFO] $1"; }
log_error() { echo "[ERROR] $1" >&2; }

log_info "=== Terraform Deployment ==="
log_info "Environment: $ENVIRONMENT"
log_info "Region: $AWS_REGION"
log_info "Action: $ACTION"

# Validate terraform directory
if [ ! -d "$TERRAFORM_DIR" ]; then
    log_error "Terraform directory not found: $TERRAFORM_DIR"
    exit 1
fi

# Check for terraform
if ! command -v terraform &> /dev/null; then
    log_error "terraform CLI not found. Please install Terraform v1.5 or later."
    exit 1
fi

# Validate terraform version
MIN_VERSION="1.5.0"
TERRAFORM_VERSION=$(terraform version | grep Terraform | awk '{print $2}' | sed 's/v//')
log_info "Terraform version: $TERRAFORM_VERSION"

cd "$TERRAFORM_DIR"

# Format check
log_info "Running terraform fmt..."
if ! terraform fmt -check -recursive .; then
    log_error "Terraform formatting issues detected. Run: terraform fmt -recursive ."
    exit 1
fi

# Validate configuration
log_info "Running terraform validate..."
terraform validate

# Initialize backend
log_info "Initializing terraform backend..."
terraform init \
    -backend-config="bucket=calitp-terraform-state-$(aws sts get-caller-identity --query Account --output text)-${AWS_REGION}" \
    -backend-config="key=${ENVIRONMENT}/terraform.tfstate" \
    -backend-config="region=${AWS_REGION}" \
    -backend-config="dynamodb_table=calitp-terraform-locks-${ENVIRONMENT}" \
    -backend-config="encrypt=true" \
    -upgrade

# Validate tfvars file
TFVARS_FILE="environments/${ENVIRONMENT}.tfvars"
if [ ! -f "$TFVARS_FILE" ]; then
    log_error "Terraform variables file not found: $TFVARS_FILE"
    exit 1
fi

log_info "Using tfvars: $TFVARS_FILE"

case "$ACTION" in
    plan)
        log_info "Running terraform plan..."
        terraform plan \
            -var-file="$TFVARS_FILE" \
            -out="${ENVIRONMENT}.tfplan"
        log_info "Plan saved to: ${ENVIRONMENT}.tfplan"
        ;;

    apply)
        log_info "Running terraform apply..."
        if [ ! -f "${ENVIRONMENT}.tfplan" ]; then
            log_error "Plan file not found: ${ENVIRONMENT}.tfplan"
            log_info "Run: ./03_deploy_terraform.sh $ENVIRONMENT $AWS_REGION plan"
            exit 1
        fi

        terraform apply \
            -auto-approve \
            "${ENVIRONMENT}.tfplan"

        log_info "Terraform apply complete"
        ;;

    destroy)
        log_info "WARNING: This will destroy infrastructure for environment: $ENVIRONMENT"
        read -p "Type 'destroy' to confirm: " confirm
        if [ "$confirm" != "destroy" ]; then
            log_info "Cancelled"
            exit 0
        fi

        terraform destroy \
            -var-file="$TFVARS_FILE" \
            -auto-approve

        log_info "Terraform destroy complete"
        ;;

    output)
        log_info "Terraform outputs:"
        terraform output -var-file="$TFVARS_FILE"
        ;;

    *)
        log_error "Unknown action: $ACTION"
        log_error "Valid actions: plan, apply, destroy, output"
        exit 1
        ;;
esac

log_info "=== Terraform Deployment Complete ==="
echo ""
echo "To view remote state:"
echo "  terraform state list"
echo "  terraform state show <resource>"
echo ""
echo "To view outputs:"
echo "  terraform output"
echo ""
