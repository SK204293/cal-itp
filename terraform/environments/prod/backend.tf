# Terraform Backend Configuration
# Using S3 with DynamoDB for state locking

terraform {
  backend "s3" {
    bucket         = "calitp-terraform-state"
    key            = "snowflake/prod/terraform.tfstate"
    region         = "us-west-2"
    encrypt        = true
    dynamodb_table = "terraform-locks"
  }
}
