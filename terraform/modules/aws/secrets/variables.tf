variable "environment" {
  description = "Environment name"
  type        = string
}

variable "project_name" {
  description = "Project name"
  type        = string
}

variable "snowflake_account" {
  description = "Snowflake account"
  type        = string
  sensitive   = true
}

variable "snowflake_user" {
  description = "Snowflake user"
  type        = string
  sensitive   = true
}

variable "snowflake_password" {
  description = "Snowflake password"
  type        = string
  sensitive   = true
}

variable "snowflake_warehouse" {
  description = "Snowflake warehouse"
  type        = string
  default     = "compute"
}

variable "snowflake_database" {
  description = "Snowflake database"
  type        = string
  default     = "calitp_raw"
}

variable "airtable_api_key" {
  description = "Airtable API key"
  type        = string
  sensitive   = true
  default     = ""
}

variable "airtable_base_id" {
  description = "Airtable base ID"
  type        = string
  default     = ""
}

variable "littlepay_client_id" {
  description = "Littlepay client ID"
  type        = string
  sensitive   = true
  default     = ""
}

variable "littlepay_client_secret" {
  description = "Littlepay client secret"
  type        = string
  sensitive   = true
  default     = ""
}

variable "littlepay_api_host" {
  description = "Littlepay API host"
  type        = string
  default     = ""
}

variable "tags" {
  description = "Tags"
  type        = map(string)
}
