"""ECS Cluster and Task Definitions Module"""

resource "aws_ecs_cluster" "main" {
  name = "${var.project_name}-cluster"

  setting {
    name  = "containerInsights"
    value = "enabled"
  }

  tags = var.tags
}

resource "aws_ecs_cluster_capacity_providers" "main" {
  cluster_name = aws_ecs_cluster.main.name

  capacity_providers = ["FARGATE", "FARGATE_SPOT"]

  default_capacity_provider_strategy {
    base              = 1
    weight            = 100
    capacity_provider = "FARGATE"
  }
}

# Task Definitions
resource "aws_ecs_task_definition" "main" {
  for_each = { for td in var.ecs_task_definitions : td.name => td }

  family                   = each.value.name
  network_mode             = "awsvpc"
  requires_compatibilities = ["FARGATE"]
  cpu                      = each.value.cpu
  memory                   = each.value.memory
  execution_role_arn       = var.ecs_execution_role
  task_role_arn            = var.ecs_task_role_arn

  container_definitions = jsonencode([{
    name             = each.value.name
    image            = "${var.ecr_registry_url}/${each.value.image}:latest"
    essential        = true
    logConfiguration = {
      logDriver = "awslogs"
      options = {
        "awslogs-group"         = "/aws/ecs/${var.project_name}/${each.value.name}"
        "awslogs-region"        = data.aws_region.current.name
        "awslogs-stream-prefix" = "ecs"
      }
    }
  }])

  tags = var.tags
}

# CloudWatch Log Groups for Tasks
resource "aws_cloudwatch_log_group" "ecs_tasks" {
  for_each = { for td in var.ecs_task_definitions : td.name => td }

  name              = "/aws/ecs/${var.project_name}/${each.value.name}"
  retention_in_days = 7

  tags = var.tags
}

data "aws_region" "current" {}

variable "project_name" {
  description = "Project name"
  type        = string
}

variable "vpc_id" {
  description = "VPC ID"
  type        = string
}

variable "private_subnets" {
  description = "Private subnet IDs"
  type        = list(string)
}

variable "ecs_task_definitions" {
  description = "Task definitions"
  type        = list(any)
}

variable "ecs_task_role_arn" {
  description = "ECS task role ARN"
  type        = string
}

variable "ecs_execution_role" {
  description = "ECS execution role ARN"
  type        = string
}

variable "ecr_registry_url" {
  description = "ECR registry URL"
  type        = string
  default     = ""
}

variable "tags" {
  description = "Tags"
  type        = map(string)
}

variable "environment" {
  description = "Environment"
  type        = string
}
