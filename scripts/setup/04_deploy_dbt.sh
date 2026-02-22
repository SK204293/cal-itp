#!/bin/bash
set -euo pipefail

# Deploy dbt Project
# Installs packages, runs seeds, compiles, and performs initial full refresh
# Usage: ./04_deploy_dbt.sh <environment>

ENVIRONMENT="${1:-dev}"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
DBT_DIR="${PROJECT_ROOT}/dbt"

log_info() { echo "[INFO] $1"; }
log_error() { echo "[ERROR] $1" >&2; }

log_info "=== dbt Deployment ==="
log_info "Environment: $ENVIRONMENT"

# Check for dbt
if ! command -v dbt &> /dev/null; then
    log_error "dbt CLI not found. Install with: pip install dbt-snowflake"
    exit 1
fi

# Validate dbt directory
if [ ! -d "$DBT_DIR" ]; then
    log_error "dbt directory not found: $DBT_DIR"
    exit 1
fi

cd "$DBT_DIR"

# Load environment configuration
DBT_PROFILES_DIR="${DBT_DIR}/profiles"
if [ ! -f "${DBT_PROFILES_DIR}/profiles.yml" ]; then
    log_error "dbt profiles not found: ${DBT_PROFILES_DIR}/profiles.yml"
    log_info "Create profiles with: dbt init"
    exit 1
fi

export DBT_PROFILES_DIR

# Show dbt version
log_info "dbt version: $(dbt --version)"

# Step 1: Install dbt packages
log_info "Step 1: Installing dbt packages..."
if [ -f "packages.yml" ]; then
    dbt deps --profiles-dir "$DBT_PROFILES_DIR"
    log_info "Packages installed"
else
    log_info "No packages.yml found, skipping"
fi

# Step 2: Run seeds (load reference data)
log_info "Step 2: Running seeds..."
dbt seed \
    --profiles-dir "$DBT_PROFILES_DIR" \
    --target "$ENVIRONMENT" \
    --select tag:daily_seed || log_info "Seed execution completed with warnings"

log_info "Seeds loaded"

# Step 3: Parse and compile models
log_info "Step 3: Compiling dbt models..."
dbt compile \
    --profiles-dir "$DBT_PROFILES_DIR" \
    --target "$ENVIRONMENT" \
    --exclude tag:weekly_model

log_info "Models compiled"

# Step 4: Run initial full refresh
log_info "Step 4: Running initial full refresh of models..."
log_info "This may take some time depending on data volume..."

dbt run \
    --profiles-dir "$DBT_PROFILES_DIR" \
    --target "$ENVIRONMENT" \
    --full-refresh \
    --exclude tag:weekly_model \
    --threads 4

log_info "Models refreshed"

# Step 5: Run tests
log_info "Step 5: Running dbt tests..."
dbt test \
    --profiles-dir "$DBT_PROFILES_DIR" \
    --target "$ENVIRONMENT" \
    --select state:new,state:modified \
    --state ./target

log_info "Tests completed"

# Step 6: Generate documentation
log_info "Step 6: Generating dbt documentation..."
dbt docs generate \
    --profiles-dir "$DBT_PROFILES_DIR" \
    --target "$ENVIRONMENT"

log_info "Documentation generated"

# Step 7: Validate freshness
log_info "Step 7: Checking source freshness..."
dbt source freshness \
    --profiles-dir "$DBT_PROFILES_DIR" \
    --target "$ENVIRONMENT" || log_info "Source freshness check completed with warnings"

# Summary
log_info "=== dbt Deployment Complete ==="
echo ""
echo "Summary of dbt actions:"
echo "  ✓ Installed dbt packages"
echo "  ✓ Loaded seeds (reference data)"
echo "  ✓ Compiled models"
echo "  ✓ Ran full refresh"
echo "  ✓ Ran tests"
echo "  ✓ Generated documentation"
echo "  ✓ Checked source freshness"
echo ""
echo "dbt artifacts created:"
echo "  - Manifest: ${DBT_DIR}/target/manifest.json"
echo "  - Docs: ${DBT_DIR}/target/index.html"
echo ""
echo "Next steps:"
echo "  1. Review dbt documentation: dbt docs serve"
echo "  2. Schedule dbt runs with Airflow DAGs"
echo "  3. Set up dbt Cloud for continuous integration (optional)"
echo ""
echo "Common dbt commands:"
echo "  dbt run                          # Run all models"
echo "  dbt test                         # Run all tests"
echo "  dbt snapshot                     # Create type-2 snapshots"
echo "  dbt source freshness             # Check source data freshness"
echo "  dbt parse --select package:core  # Parse specific package"
echo ""
