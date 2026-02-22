terraform {
  required_version = ">= 1.5.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
    snowflake = {
      source  = "Snowflake-Labs/snowflake"
      version = "~> 0.85"
    }
  }

  # Backend will be configured via -backend-config flags in CI/CD
  # Or uncomment and customize for local state
  # backend "s3" {
  #   bucket         = "calitp-terraform-state"
  #   key            = "snowflake/prod/terraform.tfstate"
  #   region         = "us-west-2"
  #   encrypt        = true
  #   dynamodb_table = "terraform-locks"
  # }
}

provider "aws" {
  region = var.aws_region

  default_tags {
    tags = {
      Environment = var.environment
      Project     = var.project_name
      CreatedBy   = "Terraform"
      CreatedDate = timestamp()
    }
  }
}

provider "snowflake" {
  account             = var.snowflake_account
  user                = var.snowflake_user
  password            = var.snowflake_password
  region              = var.snowflake_region
  warehouse           = var.snowflake_warehouse
}
