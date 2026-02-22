"""
Cal-ITP Snowflake Infrastructure - Production Environment

Root module that orchestrates all submodules for a complete data platform.
Includes:
- AWS infrastructure (VPC, MWAA, ECS, S3, Kinesis, Secrets, IAM)
- Snowflake data warehouse (databases, warehouses, roles, integrations)
- Data pipelines (Snowpipe, Streams, Tasks)
"""

locals {
  common_tags = merge(
    var.tags,
    {
      Environment = var.environment
      Project     = var.project_name
      Terraform   = "true"
    }
  )
}

# VPC Module
module "vpc" {
  source = "../../modules/aws/vpc"

  environment         = var.environment
  project_name        = var.project_name
  vpc_cidr            = var.vpc_cidr
  availability_zones  = var.availability_zones

  tags = local.common_tags
}

# IAM Module
module "iam" {
  source = "../../modules/aws/iam"

  environment       = var.environment
  project_name      = var.project_name
  aws_account_id    = var.aws_account_id
  snowflake_account = var.snowflake_account

  tags = local.common_tags
}

# S3 Module
module "s3" {
  source = "../../modules/aws/s3"

  environment             = var.environment
  project_name            = var.project_name
  data_bucket_name        = var.data_bucket_name
  staged_bucket_name      = var.staged_bucket_name
  mwaa_dags_bucket_name   = var.mwaa_dags_bucket_name
  enable_logging          = var.enable_logging
  log_retention_days      = var.log_retention_days
  snowflake_storage_role  = module.iam.snowflake_s3_role_arn

  tags = local.common_tags
}

# Secrets Manager Module
module "secrets" {
  source = "../../modules/aws/secrets"

  environment  = var.environment
  project_name = var.project_name

  tags = local.common_tags
}

# ECR Module
module "ecr" {
  source = "../../modules/aws/ecr"

  environment  = var.environment
  project_name = var.project_name

  tags = local.common_tags
}

# ECS Module
module "ecs" {
  source = "../../modules/aws/ecs"

  environment           = var.environment
  project_name          = var.project_name
  vpc_id                = module.vpc.vpc_id
  private_subnets      = module.vpc.private_subnets
  ecs_task_definitions = var.ecs_task_definitions
  ecs_task_role_arn    = module.iam.ecs_task_role_arn
  ecs_execution_role   = module.iam.ecs_execution_role_arn

  tags = local.common_tags
}

# MWAA Module
module "mwaa" {
  source = "../../modules/aws/mwaa"

  environment             = var.environment
  project_name            = var.project_name
  vpc_id                  = module.vpc.vpc_id
  private_subnets        = module.vpc.private_subnets
  security_group_ids     = [module.vpc.mwaa_security_group_id]
  dags_bucket_name        = var.mwaa_dags_bucket_name
  dags_s3_path            = "dags/"
  requirements_s3_path    = "requirements.txt"
  plugins_s3_path         = "plugins/"
  execution_role_arn      = module.iam.mwaa_execution_role_arn
  airflow_version         = var.mwaa_airflow_version
  environment_name        = var.mwaa_environment_name
  max_workers             = var.mwaa_max_workers
  instance_type           = var.mwaa_instance_type
  enable_logging          = var.enable_logging
  dag_log_retention       = var.log_retention_days
  scheduler_log_retention = var.log_retention_days
  webserver_log_retention = var.log_retention_days

  depends_on = [module.s3]

  tags = local.common_tags
}

# Kinesis Module
module "kinesis" {
  source = "../../modules/aws/kinesis"

  environment        = var.environment
  project_name       = var.project_name
  kinesis_streams    = var.kinesis_streams
  firehose_role_arn  = module.iam.kinesis_firehose_role_arn
  s3_bucket_name     = module.s3.data_bucket_arn

  tags = local.common_tags
}

# Lambda Module
module "lambda" {
  source = "../../modules/aws/lambda"

  environment       = var.environment
  project_name      = var.project_name
  vpc_id            = module.vpc.vpc_id
  private_subnets  = module.vpc.private_subnets
  lambda_role_arn   = module.iam.lambda_execution_role_arn
  secrets_arn       = module.secrets.secrets_base_arn

  tags = local.common_tags
}

# Snowflake Databases Module
module "snowflake_databases" {
  source = "../../modules/snowflake/databases"

  databases = var.snowflake_databases

  tags = local.common_tags
}

# Snowflake Warehouses Module
module "snowflake_warehouses" {
  source = "../../modules/snowflake/warehouses"

  warehouses = var.snowflake_warehouses

  tags = local.common_tags
}

# Snowflake Roles Module
module "snowflake_roles" {
  source = "../../modules/snowflake/roles"

  roles = var.snowflake_roles

  tags = local.common_tags
}

# Snowflake Storage Integration Module
module "snowflake_storage_integration" {
  source = "../../modules/snowflake/storage_integration"

  environment             = var.environment
  project_name            = var.project_name
  s3_bucket_arn          = module.s3.data_bucket_arn
  snowflake_role_arn     = module.iam.snowflake_s3_role_arn

  depends_on = [module.snowflake_roles]

  tags = local.common_tags
}

# Snowflake Pipes Module
module "snowflake_pipes" {
  source = "../../modules/snowflake/pipes"

  environment        = var.environment
  project_name       = var.project_name
  storage_integration = module.snowflake_storage_integration.integration_name

  depends_on = [module.snowflake_databases, module.snowflake_storage_integration]

  tags = local.common_tags
}

# Snowflake Streams Module
module "snowflake_streams" {
  source = "../../modules/snowflake/streams"

  environment = var.environment

  depends_on = [module.snowflake_databases]

  tags = local.common_tags
}

# Snowflake Tasks Module
module "snowflake_tasks" {
  source = "../../modules/snowflake/tasks"

  environment = var.environment

  depends_on = [module.snowflake_databases, module.snowflake_warehouses]

  tags = local.common_tags
}
