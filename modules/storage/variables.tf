variable "bucket_name" {
  type = string
}

variable "allowed_origins" {
  type = list(string)
}

variable "force_destroy" {
  description = "true면 사진이 남아 있어도 버킷을 삭제한다."
  type        = bool
  default     = false
}
