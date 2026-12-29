variable "name" {
  type = string
}

variable "initial_image_uri" {
  description = "람다를 처음 만들 때만 쓰는 이미지. 이후 버전은 백엔드 CD가 바꾼다."
  type        = string
}

variable "subnet_ids" {
  type = list(string)
}

variable "security_group_id" {
  type = string
}

variable "environment" {
  description = "두 람다가 함께 쓰는 환경 변수. 비밀값은 넣지 않는다."
  type        = map(string)
}

variable "allowed_origins" {
  type = list(string)
}

variable "queue_arn" {
  type = string
}

variable "photos_bucket_arn" {
  type = string
}

variable "parameter_path_arn" {
  type = string
}

variable "schedule_arn_pattern" {
  type = string
}

variable "scheduler_role_arn" {
  type = string
}

variable "api_memory_mb" {
  type    = number
  default = 2048
}

variable "worker_memory_mb" {
  type    = number
  default = 2048
}

variable "worker_timeout_seconds" {
  type = number
}

variable "worker_max_concurrency" {
  type    = number
  default = 2
}

variable "snap_start_enabled" {
  description = "적용 전 첫 응답 시간을 먼저 측정한 뒤 켠다."
  type        = bool
  default     = false
}
