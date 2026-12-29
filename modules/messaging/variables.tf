variable "name" {
  type = string
}

variable "worker_timeout_seconds" {
  type = number
}

variable "outbox_sweep_enabled" {
  type    = bool
  default = false
}
