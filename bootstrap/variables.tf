variable "project" {
  type    = string
  default = "zeroonetwo"
}

variable "region" {
  type    = string
  default = "ap-northeast-2"
}

variable "state_bucket" {
  description = "scripts/create-state-bucket.sh로 만든 버킷 이름"
  type        = string
}

variable "alert_email" {
  description = "예산 알림을 받을 주소. 공개 레포이므로 커밋하지 않는다."
  type        = string
  sensitive   = true
}

variable "monthly_budget_usd" {
  type    = string
  default = "50"
}

variable "github_org" {
  type    = string
  default = "TEAM-ZEROONETWO"
}

variable "github_org_id" {
  type    = number
  default = 373057168
}

variable "infra_repository" {
  description = "레포를 다시 만들면 id가 바뀐다. gh api repos/TEAM-ZEROONETWO/ZEROONETWO-INFRA --jq .id 로 확인"
  type        = object({ name = string, id = number })
  default     = { name = "ZEROONETWO-INFRA", id = 1516815726 }
}

variable "backend_repository" {
  type    = object({ name = string, id = number })
  default = { name = "ZEROONETWO-BACKEND", id = 1509785647 }
}
