# Dockerfile for MWAA-compatible Airflow with custom dependencies
# Based on official Apache Airflow base image for MWAA compatibility

FROM apache/airflow:2.8.1-python3.11

# Set environment variables
ENV AIRFLOW_HOME=/usr/local/airflow \
    PYTHONUNBUFFERED=1

# Switch to root for package installation
USER root

# Install system dependencies
RUN apt-get update && apt-get install -y \
    build-essential \
    curl \
    git \
    jq \
    postgresql-client \
    wget \
    && apt-get clean \
    && rm -rf /var/lib/apt/lists/*

# Switch back to airflow user
USER airflow

# Copy requirements.txt and install Python dependencies
COPY requirements.txt /tmp/requirements.txt
RUN pip install --no-cache-dir -r /tmp/requirements.txt

# Copy helpers and plugins
COPY dags /usr/local/airflow/dags
COPY helpers /usr/local/airflow/dags/helpers
COPY plugins /usr/local/airflow/plugins
COPY config /usr/local/airflow/config

# Health check
HEALTHCHECK --interval=30s --timeout=10s --start-period=5s --retries=3 \
    CMD curl -f http://localhost:8080/health || exit 1

WORKDIR $AIRFLOW_HOME

# Expose Airflow web UI port
EXPOSE 8080

# Default command (overridden by MWAA)
CMD ["airflow", "webserver"]
