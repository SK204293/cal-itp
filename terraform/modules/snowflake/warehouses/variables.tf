variable "warehouses" {
  description = "Snowflake warehouses configuration"
  type = map(object({
    size                = string
    auto_suspend        = number
    auto_resume         = bool
    initially_suspended = bool
  }))
}

variable "tags" {
  description = "Tags"
  type        = map(string)
  default     = {}
}
