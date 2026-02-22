#!/bin/bash

###############################################################################
# Cal-ITP Snowflake DDL Master Runner Script
#
# Purpose: Execute all Snowflake DDL scripts in correct order
#
# Usage: ./run_all.sh <snowflake_account> <user> <warehouse>
#
# Example:
#   ./run_all.sh xy12345.us-west-2 admin_user TRANSFORM_WH
#
# Prerequisites:
#   1. Install Snowflake CLI (snowsql)
#   2. Configure Snowflake connection in ~/.snowsql/config
#   3. Have appropriate IAM credentials/API keys
#   4. Run from project root directory
#
# Scripts Executed in Order:
#   01_databases/create_databases.sql
#   02_schemas/create_schemas.sql
#   03_warehouses/create_warehouses.sql
#   04_roles/create_roles.sql
#   05_storage_integration/create_storage_integration.sql
#   06_file_formats/create_file_formats.sql
#   07_stages/create_stages.sql
#   08_pipes/create_pipes.sql
#   09_streams/create_streams.sql
#   10_tasks/create_tasks.sql
#   11_dynamic_tables/create_dynamic_tables.sql
#   12_alerts/create_alerts.sql
#   13_masking_policies/create_masking_policies.sql
#
# Author: Cal-ITP Data Infrastructure Team
# Created: 2026-02-21
# Last Modified: 2026-02-21
#
###############################################################################

set -euo pipefail

# Color codes for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Configuration
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
LOG_DIR="${SCRIPT_DIR}/logs"
TIMESTAMP=$(date +%Y%m%d_%H%M%S)
LOG_FILE="${LOG_DIR}/snowflake_ddl_${TIMESTAMP}.log"

# Default values
SNOWFLAKE_ACCOUNT="${1:-}"
SNOWFLAKE_USER="${2:-}"
WAREHOUSE="${3:-TRANSFORM_WH}"

# ============================================================================
# Functions
# ============================================================================

print_banner() {
    echo ""
    echo -e "${BLUE}========================================================================${NC}"
    echo -e "${BLUE}Cal-ITP Snowflake DDL Master Runner${NC}"
    echo -e "${BLUE}========================================================================${NC}"
    echo ""
}

print_usage() {
    echo -e "${YELLOW}Usage:${NC} $0 <snowflake_account> <snowflake_user> [warehouse]"
    echo ""
    echo -e "${YELLOW}Arguments:${NC}"
    echo "  snowflake_account   Snowflake account ID (e.g., xy12345.us-west-2)"
    echo "  snowflake_user      Snowflake user (e.g., admin_user)"
    echo "  warehouse           Warehouse to use (default: TRANSFORM_WH)"
    echo ""
    echo -e "${YELLOW}Example:${NC}"
    echo "  $0 xy12345.us-west-2 admin_user TRANSFORM_WH"
    echo ""
}

print_error() {
    echo -e "${RED}ERROR: $1${NC}" >&2
}

print_success() {
    echo -e "${GREEN}✓ $1${NC}"
}

print_info() {
    echo -e "${BLUE}→ $1${NC}"
}

print_warning() {
    echo -e "${YELLOW}⚠ $1${NC}"
}

create_log_directory() {
    if [[ ! -d "$LOG_DIR" ]]; then
        mkdir -p "$LOG_DIR"
        print_success "Created log directory: $LOG_DIR"
    fi
}

validate_inputs() {
    if [[ -z "$SNOWFLAKE_ACCOUNT" ]]; then
        print_error "Snowflake account ID is required"
        print_usage
        exit 1
    fi

    if [[ -z "$SNOWFLAKE_USER" ]]; then
        print_error "Snowflake user is required"
        print_usage
        exit 1
    fi

    print_info "Snowflake Account: $SNOWFLAKE_ACCOUNT"
    print_info "Snowflake User: $SNOWFLAKE_USER"
    print_info "Warehouse: $WAREHOUSE"
}

check_snowsql_installed() {
    if ! command -v snowsql &> /dev/null; then
        print_error "snowsql is not installed or not in PATH"
        echo "Please install Snowflake CLI: https://docs.snowflake.com/en/user-guide/snowsql.html"
        exit 1
    fi
    print_success "snowsql found at: $(command -v snowsql)"
}

test_snowflake_connection() {
    print_info "Testing Snowflake connection..."
    if snowsql -a "$SNOWFLAKE_ACCOUNT" -u "$SNOWFLAKE_USER" -q "SELECT CURRENT_USER();" > /dev/null 2>&1; then
        print_success "Snowflake connection successful"
    else
        print_error "Failed to connect to Snowflake"
        echo "Please verify:"
        echo "  1. Account ID is correct"
        echo "  2. User credentials are valid"
        echo "  3. ~/.snowsql/config is properly configured"
        exit 1
    fi
}

run_script() {
    local script_path="$1"
    local script_name=$(basename "$script_path")
    local script_number=$(echo "$script_name" | cut -d'/' -f1)

    echo ""
    print_info "Running: $script_number - $script_name"
    echo "  File: $script_path"
    echo "  Log: $LOG_FILE"

    if snowsql \
        -a "$SNOWFLAKE_ACCOUNT" \
        -u "$SNOWFLAKE_USER" \
        -w "$WAREHOUSE" \
        -f "$script_path" \
        >> "$LOG_FILE" 2>&1; then
        print_success "Completed: $script_number"
        return 0
    else
        print_error "Failed: $script_number"
        echo "See log file for details: $LOG_FILE"
        return 1
    fi
}

print_summary() {
    local total_scripts=$1
    local succeeded_scripts=$2
    local failed_scripts=$3

    echo ""
    echo -e "${BLUE}========================================================================${NC}"
    echo -e "${BLUE}Summary${NC}"
    echo -e "${BLUE}========================================================================${NC}"
    echo "Total Scripts: $total_scripts"
    echo -e "Succeeded: ${GREEN}$succeeded_scripts${NC}"

    if [[ $failed_scripts -gt 0 ]]; then
        echo -e "Failed: ${RED}$failed_scripts${NC}"
    else
        echo -e "Failed: ${GREEN}0${NC}"
    fi

    echo "Log File: $LOG_FILE"
    echo ""
}

# ============================================================================
# Main Execution
# ============================================================================

main() {
    print_banner
    validate_inputs
    create_log_directory
    check_snowsql_installed
    test_snowflake_connection

    echo ""
    print_info "Starting DDL script execution at $(date)"
    echo ""

    # Initialize counters
    total_scripts=0
    succeeded_scripts=0
    failed_scripts=0

    # Array of scripts to execute in order
    declare -a scripts=(
        "01_databases/create_databases.sql"
        "02_schemas/create_schemas.sql"
        "03_warehouses/create_warehouses.sql"
        "04_roles/create_roles.sql"
        "05_storage_integration/create_storage_integration.sql"
        "06_file_formats/create_file_formats.sql"
        "07_stages/create_stages.sql"
        "08_pipes/create_pipes.sql"
        "09_streams/create_streams.sql"
        "10_tasks/create_tasks.sql"
        "11_dynamic_tables/create_dynamic_tables.sql"
        "12_alerts/create_alerts.sql"
        "13_masking_policies/create_masking_policies.sql"
    )

    # Execute each script
    for script in "${scripts[@]}"; do
        script_path="${SCRIPT_DIR}/${script}"
        ((total_scripts++))

        if [[ ! -f "$script_path" ]]; then
            print_warning "Script not found: $script_path"
            ((failed_scripts++))
            continue
        fi

        if run_script "$script_path"; then
            ((succeeded_scripts++))
        else
            ((failed_scripts++))
            print_warning "Continuing with next script..."
        fi
    done

    # Print summary
    print_summary "$total_scripts" "$succeeded_scripts" "$failed_scripts"

    # Exit with appropriate status
    if [[ $failed_scripts -eq 0 ]]; then
        echo -e "${GREEN}========================================================================${NC}"
        echo -e "${GREEN}All DDL scripts executed successfully!${NC}"
        echo -e "${GREEN}========================================================================${NC}"
        echo ""
        echo -e "${BLUE}Next Steps:${NC}"
        echo "  1. Review all table definitions for accuracy"
        echo "  2. Update S3 bucket ARNs in storage integration (if needed)"
        echo "  3. Configure AWS IAM role trust relationships"
        echo "  4. Enable S3 event notifications on data buckets"
        echo "  5. Resume disabled tasks: ALTER TASK task_name RESUME;"
        echo "  6. Run initial data load: ALTER PIPE pipe_name REFRESH;"
        echo "  7. Verify data ingestion in raw tables"
        echo "  8. Run dbt models for data transformation"
        echo ""
        exit 0
    else
        echo -e "${RED}========================================================================${NC}"
        echo -e "${RED}Some scripts failed. Please review logs and rerun.${NC}"
        echo -e "${RED}========================================================================${NC}"
        exit 1
    fi
}

# Execute main function
main "$@"
