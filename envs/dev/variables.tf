variable "project" {
  type    = string
  default = "zeroonetwo"
}

variable "region" {
  type    = string
  default = "ap-northeast-2"
}

variable "alert_email" {
  description = "알람을 받을 주소. CI에서는 TF_VAR_alert_email로 넘긴다."
  type        = string
  sensitive   = true
}

variable "initial_image_tag" {
  description = "ECR에 처음 올린 이미지 태그(커밋 SHA). 람다를 처음 만들 때만 쓴다."
  type        = string
}

variable "db_password_version" {
  description = "DB 비밀번호를 바꿀 때 1씩 올린다. 이전 값으로 되돌리지 않는다."
  type        = number
  default     = 1
}

variable "allowed_origins" {
  description = "API와 사진 업로드를 허용할 프론트엔드 주소"
  type        = list(string)
  default     = ["http://localhost:3000", "http://localhost:5173"]
}
