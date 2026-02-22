variable "databases" {
  description = "Snowflake databases to create"
  type = map(object({
    description = string
  }))
}

variable "tags" {
  description = "Tags"
  type        = map(string)
  default     = {}
}
