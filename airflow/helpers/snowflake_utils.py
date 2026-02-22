"""Snowflake utility functions for Airflow DAGs."""

import logging
from typing import Dict, List, Any, Optional
import snowflake.connector
from airflow.models import Variable

logger = logging.getLogger(__name__)


def get_snowflake_connection() -> snowflake.connector.SnowflakeConnection:
    """
    Establish and return a Snowflake connection using Airflow Variable credentials.

    Returns:
        snowflake.connector.SnowflakeConnection: Active Snowflake connection

    Raises:
        Exception: If connection fails
    """
    try:
        connection_params = {
            "account": Variable.get("SNOWFLAKE_ACCOUNT"),
            "user": Variable.get("SNOWFLAKE_USER"),
            "password": Variable.get("SNOWFLAKE_PASSWORD"),
            "warehouse": Variable.get("SNOWFLAKE_WAREHOUSE", "compute"),
            "database": Variable.get("SNOWFLAKE_DATABASE", "calitp_raw"),
            "schema": Variable.get("SNOWFLAKE_SCHEMA", "raw"),
            "role": Variable.get("SNOWFLAKE_ROLE", "transformer"),
        }
        conn = snowflake.connector.connect(**connection_params)
        logger.info("Successfully connected to Snowflake")
        return conn
    except Exception as e:
        logger.error(f"Failed to connect to Snowflake: {str(e)}")
        raise


def run_snowflake_query(
    query: str,
    connection: Optional[snowflake.connector.SnowflakeConnection] = None,
    return_results: bool = False,
) -> Optional[List[Any]]:
    """
    Execute a query against Snowflake.

    Args:
        query (str): SQL query to execute
        connection (Optional[SnowflakeConnection]): Existing connection or creates new
        return_results (bool): Whether to return query results

    Returns:
        Optional[List[Any]]: Query results if return_results=True, else None

    Raises:
        Exception: If query execution fails
    """
    conn = connection or get_snowflake_connection()
    try:
        cursor = conn.cursor()
        cursor.execute(query)
        if return_results:
            results = cursor.fetchall()
            logger.info(f"Query returned {len(results)} rows")
            return results
        logger.info(f"Query executed successfully")
        return None
    except Exception as e:
        logger.error(f"Snowflake query failed: {str(e)}")
        raise
    finally:
        if not connection:
            conn.close()


def check_freshness(
    table_name: str,
    max_age_hours: int = 24,
    connection: Optional[snowflake.connector.SnowflakeConnection] = None,
) -> bool:
    """
    Check if a Snowflake table has been updated within max_age_hours.

    Args:
        table_name (str): Full table name (schema.table or database.schema.table)
        max_age_hours (int): Maximum age in hours before considered stale
        connection (Optional[SnowflakeConnection]): Existing connection or creates new

    Returns:
        bool: True if fresh, False if stale or table doesn't exist

    Raises:
        Exception: If connection or query fails
    """
    conn = connection or get_snowflake_connection()
    try:
        cursor = conn.cursor()
        query = f"""
        SELECT DATEDIFF(hours, MAX(LAST_MODIFIED), CURRENT_TIMESTAMP()) AS age_hours
        FROM SNOWFLAKE.ACCOUNT_USAGE.TABLES
        WHERE TABLE_NAME = '{table_name.split('.')[-1].upper()}'
            AND SCHEMA_NAME = '{table_name.split('.')[-2].upper()}'
        """
        cursor.execute(query)
        result = cursor.fetchone()

        if result is None:
            logger.warning(f"Table {table_name} not found in ACCOUNT_USAGE")
            return False

        age_hours = result[0]
        is_fresh = age_hours <= max_age_hours
        status = "FRESH" if is_fresh else "STALE"
        logger.info(f"Table {table_name} is {status} ({age_hours} hours old, max {max_age_hours})")
        return is_fresh
    except Exception as e:
        logger.error(f"Failed to check freshness for {table_name}: {str(e)}")
        raise
    finally:
        if not connection:
            conn.close()


def get_table_row_count(
    table_name: str,
    connection: Optional[snowflake.connector.SnowflakeConnection] = None,
) -> int:
    """
    Get the row count of a Snowflake table.

    Args:
        table_name (str): Full table name
        connection (Optional[SnowflakeConnection]): Existing connection or creates new

    Returns:
        int: Number of rows in table

    Raises:
        Exception: If connection or query fails
    """
    conn = connection or get_snowflake_connection()
    try:
        cursor = conn.cursor()
        query = f"SELECT COUNT(*) FROM {table_name}"
        cursor.execute(query)
        result = cursor.fetchone()
        row_count = result[0] if result else 0
        logger.info(f"Table {table_name} has {row_count} rows")
        return row_count
    except Exception as e:
        logger.error(f"Failed to get row count for {table_name}: {str(e)}")
        raise
    finally:
        if not connection:
            conn.close()


def execute_procedure(
    procedure_name: str,
    params: Optional[Dict[str, Any]] = None,
    connection: Optional[snowflake.connector.SnowflakeConnection] = None,
) -> Dict[str, Any]:
    """
    Execute a Snowflake stored procedure.

    Args:
        procedure_name (str): Full procedure name
        params (Optional[Dict]): Procedure parameters
        connection (Optional[SnowflakeConnection]): Existing connection or creates new

    Returns:
        Dict: Procedure output/results

    Raises:
        Exception: If execution fails
    """
    conn = connection or get_snowflake_connection()
    try:
        cursor = conn.cursor()
        param_str = ", ".join([f"'{v}'" if isinstance(v, str) else str(v)
                              for v in (params.values() if params else [])])
        call_statement = f"CALL {procedure_name}({param_str})" if param_str else f"CALL {procedure_name}()"
        cursor.execute(call_statement)
        logger.info(f"Procedure {procedure_name} executed successfully")
        return {"status": "success", "rows_affected": cursor.rowcount}
    except Exception as e:
        logger.error(f"Procedure execution failed for {procedure_name}: {str(e)}")
        raise
    finally:
        if not connection:
            conn.close()
