"""MWAA Environment Module"""

resource "aws_mwaa_environment" "main" {
  name              = var.environment_name
  airflow_version   = var.airflow_version
  environment_class = var.instance_type
  max_workers       = var.max_workers
  min_workers       = 1
  scheduled_execution_role_arn = var.execution_role_arn

  dag_s3_path            = var.dags_s3_path
  requirements_s3_path   = var.requirements_s3_path
  plugins_s3_path        = var.plugins_s3_path
  source_bucket_arn      = "arn:aws:s3:::${var.dags_bucket_name}"

  network_configuration {
    subnet_ids            = var.private_subnets
    security_group_ids    = var.security_group_ids
    max_workers           = var.max_workers
  }

  logging_configuration {
    airflow_logs {
      cloudwatch_log_group_arn = "${aws_cloudwatch_log_group.airflow.arn}:*"
      enabled                  = var.enable_logging
      log_level                = "INFO"
    }

    dag_processing_logs {
      cloudwatch_log_group_arn = "${aws_cloudwatch_log_group.dag_processing.arn}:*"
      enabled                  = var.enable_logging
      log_level                = "INFO"
    }

    scheduler_logs {
      cloudwatch_log_group_arn = "${aws_cloudwatch_log_group.scheduler.arn}:*"
      enabled                  = var.enable_logging
      log_level                = "INFO"
    }

    task_logs {
      cloudwatch_log_group_arn = "${aws_cloudwatch_log_group.task.arn}:*"
      enabled                  = var.enable_logging
      log_level                = "INFO"
    }

    webserver_logs {
      cloudwatch_log_group_arn = "${aws_cloudwatch_log_group.webserver.arn}:*"
      enabled                  = var.enable_logging
      log_level                = "INFO"
    }

    worker_logs {
      cloudwatch_log_group_arn = "${aws_cloudwatch_log_group.worker.arn}:*"
      enabled                  = var.enable_logging
      log_level                = "INFO"
    }
  }

  airflow_configuration_options = {
    "core-catchup_by_default"           = "false"
    "core-parallelism"                  = "32"
    "core-dag_concurrency"              = "16"
    "core-max_active_tasks_per_dag"     = "16"
    "core-dags_are_paused_at_creation"  = "false"
    "scheduler-catchup_mode"            = "false"
    "webserver-expose_config"           = "true"
  }

  tags = var.tags

  depends_on = [aws_cloudwatch_log_group.airflow]
}

# CloudWatch Log Groups
resource "aws_cloudwatch_log_group" "airflow" {
  name              = "/aws/airflow/${var.environment_name}/airflow"
  retention_in_days = var.dag_log_retention

  tags = var.tags
}

resource "aws_cloudwatch_log_group" "dag_processing" {
  name              = "/aws/airflow/${var.environment_name}/dag-processing"
  retention_in_days = var.dag_log_retention

  tags = var.tags
}

resource "aws_cloudwatch_log_group" "scheduler" {
  name              = "/aws/airflow/${var.environment_name}/scheduler"
  retention_in_days = var.scheduler_log_retention

  tags = var.tags
}

resource "aws_cloudwatch_log_group" "task" {
  name              = "/aws/airflow/${var.environment_name}/task"
  retention_in_days = var.dag_log_retention

  tags = var.tags
}

resource "aws_cloudwatch_log_group" "webserver" {
  name              = "/aws/airflow/${var.environment_name}/webserver"
  retention_in_days = var.webserver_log_retention

  tags = var.tags
}

resource "aws_cloudwatch_log_group" "worker" {
  name              = "/aws/airflow/${var.environment_name}/worker"
  retention_in_days = var.dag_log_retention

  tags = var.tags
}
