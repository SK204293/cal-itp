#!/bin/bash
set -euo pipefail

# DBT Runner Entrypoint
# Accepts dbt commands and manages execution, logging, and error handling

LOG_LEVEL="${LOG_LEVEL:-INFO}"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# Logging functions
log() {
    echo "[$(date +'%Y-%m-%d %H:%M:%S')] [$1] $2"
}

log_info() { log "INFO" "$1"; }
log_error() { log "ERROR" "$1"; }
log_debug() { [[ "$LOG_LEVEL" == "DEBUG" ]] && log "DEBUG" "$1" || true; }

# Check required environment variables
check_env_vars() {
    local required_vars=(
        "SNOWFLAKE_ACCOUNT"
        "SNOWFLAKE_USER"
        "SNOWFLAKE_PASSWORD"
        "SNOWFLAKE_DATABASE"
        "SNOWFLAKE_WAREHOUSE"
    )

    for var in "${required_vars[@]}"; do
        if [[ -z "${!var:-}" ]]; then
            log_error "Required environment variable not set: $var"
            return 1
        fi
    done

    log_info "All required environment variables are set"
    return 0
}

# Parse and validate dbt command
validate_dbt_command() {
    local cmd="$1"

    case "$cmd" in
        run|test|compile|snapshot|docs|freshness)
            log_info "Valid dbt command: $cmd"
            return 0
            ;;
        *)
            log_error "Invalid dbt command: $cmd"
            log_error "Valid commands: run, test, compile, snapshot, docs, freshness"
            return 1
            ;;
    esac
}

# Execute dbt command with proper error handling
execute_dbt_command() {
    local cmd="$1"
    local extra_args="${2:-}"
    local dbt_dir="/app/dbt_project"

    if [[ ! -d "$dbt_dir" ]]; then
        log_error "dbt project directory not found: $dbt_dir"
        return 1
    fi

    cd "$dbt_dir"
    log_info "Changed to dbt project directory: $dbt_dir"

    # Build dbt command
    local dbt_cmd="dbt"

    case "$cmd" in
        run)
            dbt_cmd="$dbt_cmd run $extra_args"
            ;;
        test)
            dbt_cmd="$dbt_cmd test $extra_args"
            ;;
        compile)
            dbt_cmd="$dbt_cmd compile $extra_args"
            ;;
        snapshot)
            dbt_cmd="$dbt_cmd snapshot $extra_args"
            ;;
        docs)
            dbt_cmd="$dbt_cmd docs generate $extra_args"
            ;;
        freshness)
            dbt_cmd="$dbt_cmd source freshness $extra_args"
            ;;
    esac

    log_info "Executing: $dbt_cmd"

    # Execute with proper logging
    if eval "$dbt_cmd"; then
        log_info "dbt command succeeded: $cmd"
        return 0
    else
        local exit_code=$?
        log_error "dbt command failed: $cmd (exit code: $exit_code)"
        return $exit_code
    fi
}

# Main execution
main() {
    log_info "Starting dbt runner"

    # Validate environment
    if ! check_env_vars; then
        log_error "Environment validation failed"
        return 1
    fi

    # Get command from arguments or environment
    local cmd="${1:-${DBT_COMMAND:-}}"

    if [[ -z "$cmd" ]]; then
        log_error "No dbt command specified. Pass as first argument or set DBT_COMMAND env var."
        log_error "Usage: entrypoint.sh <command> [extra_args]"
        return 1
    fi

    # Validate command
    if ! validate_dbt_command "$cmd"; then
        return 1
    fi

    # Get extra arguments if provided
    local extra_args="${2:-}"
    if [[ -n "$extra_args" ]]; then
        log_debug "Extra arguments: $extra_args"
    fi

    # Execute
    if execute_dbt_command "$cmd" "$extra_args"; then
        log_info "dbt runner completed successfully"
        return 0
    else
        log_error "dbt runner failed"
        return 1
    fi
}

# Trap errors
trap 'log_error "Script exited with error"; exit 1' ERR

# Run main
main "$@"
exit $?
