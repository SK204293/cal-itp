FROM python:3.11-slim

WORKDIR /app

RUN apt-get update && apt-get install -y --no-install-recommends \
    git \
    curl \
    && rm -rf /var/lib/apt/lists/*

COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt

# Copy dbt project - assumes it exists at build time
# In production, clone from git or mount as volume
COPY dbt_project ./dbt_project

COPY entrypoint.sh .
RUN chmod +x entrypoint.sh

ENV PYTHONUNBUFFERED=1
ENV LOG_LEVEL=INFO

ENTRYPOINT ["/app/entrypoint.sh"]
