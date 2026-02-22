#!/bin/bash
set -euo pipefail

# Build and Push Container Images to ECR
# Builds Docker images for all services and pushes to AWS ECR
# Usage: ./06_build_containers.sh <aws_region> [service_name]

AWS_REGION="${1:-us-west-2}"
SERVICE_NAME="${2:-all}"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
CONTAINERS_DIR="${PROJECT_ROOT}/ecs/containers"

log_info() { echo "[INFO] $1"; }
log_error() { echo "[ERROR] $1" >&2; }

log_info "=== Container Build and Push ==="
log_info "Region: $AWS_REGION"
log_info "Service: $SERVICE_NAME"

# Check for Docker
if ! command -v docker &> /dev/null; then
    log_error "Docker not found. Please install Docker Desktop or Docker Engine."
    exit 1
fi

# Check Docker daemon
docker ps > /dev/null 2>&1 || {
    log_error "Docker daemon not running. Start Docker and try again."
    exit 1
}

# Check for AWS CLI
if ! command -v aws &> /dev/null; then
    log_error "AWS CLI not found. Please install AWS CLI v2."
    exit 1
fi

# Get AWS account ID
AWS_ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text)
log_info "AWS Account ID: $AWS_ACCOUNT_ID"

# ECR registry
ECR_REGISTRY="${AWS_ACCOUNT_ID}.dkr.ecr.${AWS_REGION}.amazonaws.com"
log_info "ECR Registry: $ECR_REGISTRY"

# Authenticate Docker with ECR
log_info "Authenticating Docker with ECR..."
aws ecr get-login-password --region "$AWS_REGION" | \
    docker login --username AWS --password-stdin "$ECR_REGISTRY"

log_info "Docker authenticated with ECR"

# List of services
SERVICES=("gtfs-downloader" "airtable-extractor" "dbt-runner" "gtfs-rt-producer" "payments-etl")

# Filter services if specific service requested
if [ "$SERVICE_NAME" != "all" ]; then
    if [[ ! " ${SERVICES[@]} " =~ " ${SERVICE_NAME} " ]]; then
        log_error "Unknown service: $SERVICE_NAME"
        log_error "Valid services: ${SERVICES[*]}"
        exit 1
    fi
    SERVICES=("$SERVICE_NAME")
fi

# Build and push each service
for service in "${SERVICES[@]}"; do
    service_dir="${CONTAINERS_DIR}/${service}"

    if [ ! -d "$service_dir" ]; then
        log_error "Service directory not found: $service_dir"
        continue
    fi

    log_info ""
    log_info "Building service: $service"

    # Check Dockerfile
    if [ ! -f "${service_dir}/Dockerfile" ]; then
        log_error "Dockerfile not found: ${service_dir}/Dockerfile"
        continue
    fi

    # Determine image tag
    GIT_COMMIT=$(git -C "$PROJECT_ROOT" rev-parse --short HEAD 2>/dev/null || echo "local")
    GIT_BRANCH=$(git -C "$PROJECT_ROOT" rev-parse --abbrev-ref HEAD 2>/dev/null || echo "main")
    BUILD_DATE=$(date -u +'%Y-%m-%dT%H:%M:%SZ')

    IMAGE_NAME="calitp-${service}"
    IMAGE_TAG="${GIT_BRANCH}-${GIT_COMMIT}"
    FULL_IMAGE_URI="${ECR_REGISTRY}/${IMAGE_NAME}:${IMAGE_TAG}"
    LATEST_IMAGE_URI="${ECR_REGISTRY}/${IMAGE_NAME}:latest"

    log_info "Image URI: $FULL_IMAGE_URI"

    # Build image
    log_info "Building Docker image..."
    docker build \
        --file "${service_dir}/Dockerfile" \
        --tag "$FULL_IMAGE_URI" \
        --tag "$LATEST_IMAGE_URI" \
        --label "git.commit=${GIT_COMMIT}" \
        --label "git.branch=${GIT_BRANCH}" \
        --label "build.date=${BUILD_DATE}" \
        --label "service=${service}" \
        "$service_dir"

    log_info "Image built successfully"

    # Create ECR repository if it doesn't exist
    if ! aws ecr describe-repositories \
        --repository-names "$IMAGE_NAME" \
        --region "$AWS_REGION" 2>/dev/null; then

        log_info "Creating ECR repository: $IMAGE_NAME"
        aws ecr create-repository \
            --repository-name "$IMAGE_NAME" \
            --region "$AWS_REGION" \
            --encryption-configuration encryptionType=AES \
            --tags Key=Application,Value=CalITP Key=Service,Value="$service"
    fi

    # Push image
    log_info "Pushing image to ECR..."
    docker push "$FULL_IMAGE_URI"
    docker push "$LATEST_IMAGE_URI"

    log_info "Image pushed successfully"

    # Get image digest
    IMAGE_DIGEST=$(docker inspect --format='{{index .RepoDigests 0}}' "$FULL_IMAGE_URI" | cut -d'@' -f2)
    log_info "Image digest: $IMAGE_DIGEST"

    # List ECR images
    log_info "ECR images for $IMAGE_NAME:"
    aws ecr describe-images \
        --repository-name "$IMAGE_NAME" \
        --region "$AWS_REGION" \
        --query 'imageDetails[*].[imageDigest,imageTags,imageSizeInBytes]' \
        --output table
done

log_info "=== Container Build and Push Complete ==="
echo ""
echo "Summary:"
echo "  AWS Account: $AWS_ACCOUNT_ID"
echo "  Region: $AWS_REGION"
echo "  ECR Registry: $ECR_REGISTRY"
echo "  Services built: ${SERVICES[@]}"
echo ""
echo "Next steps:"
echo "  1. Update ECS task definitions with new image URIs"
echo "  2. Update ECS services: aws ecs update-service --cluster calitp --service gtfs-downloader --force-new-deployment"
echo "  3. Monitor ECS task rollout"
echo ""
echo "To view images:"
echo "  aws ecr describe-images --repository-name calitp-gtfs-downloader --region $AWS_REGION"
echo ""
echo "To clean up old images:"
echo "  aws ecr batch-delete-image --repository-name calitp-gtfs-downloader --image-ids imageTag=<old-tag> --region $AWS_REGION"
echo ""
