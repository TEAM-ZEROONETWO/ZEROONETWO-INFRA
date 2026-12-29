variable "name" {
  type = string
}

variable "subnet_ids" {
  type = list(string)
}

variable "security_group_id" {
  type = string
}

variable "parameter_prefix" {
  description = "앱이 비밀값을 읽는 Parameter Store 경로"
  type        = string
}

variable "instance_class" {
  type    = string
  default = "db.t4g.micro"
}

variable "db_name" {
  type    = string
  default = "zeroonetwo"
}

variable "username" {
  type    = string
  default = "zeroonetwo"
}

variable "password_version" {
  type    = number
  default = 1
}

variable "backup_retention_days" {
  type    = number
  default = 1
}

variable "deletion_protection" {
  type    = bool
  default = false
}
