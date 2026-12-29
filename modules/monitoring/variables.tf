variable "name" {
  type = string
}

variable "alert_email" {
  type      = string
  sensitive = true
}

variable "dlq_name" {
  type = string
}

variable "function_names" {
  type = map(string)
}

variable "api_id" {
  type = string
}

variable "db_identifier" {
  type = string
}
