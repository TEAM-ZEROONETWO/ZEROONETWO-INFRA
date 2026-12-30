data "aws_caller_identity" "current" {}

data "aws_ecr_repository" "backend" {
  name = "${var.project}-backend"
}

locals {
  name                   = "${var.project}-dev"
  account_id             = data.aws_caller_identity.current.account_id
  parameter_prefix       = "/${var.project}/dev/app"
  worker_timeout_seconds = 120
}

module "network" {
  source = "../../modules/network"

  name   = local.name
  region = var.region
}

module "database" {
  source = "../../modules/database"

  name              = local.name
  subnet_ids        = module.network.db_subnet_ids
  security_group_id = module.network.db_security_group_id
  parameter_prefix  = local.parameter_prefix
  password_version  = var.db_password_version
}

module "storage" {
  source = "../../modules/storage"

  bucket_name     = "${local.name}-photos-${local.account_id}"
  allowed_origins = var.allowed_origins
}

module "messaging" {
  source = "../../modules/messaging"

  name                   = local.name
  worker_timeout_seconds = local.worker_timeout_seconds
}

module "compute" {
  source = "../../modules/compute"

  name              = local.name
  initial_image_uri = "${data.aws_ecr_repository.backend.repository_url}:${var.initial_image_tag}"

  subnet_ids        = module.network.app_subnet_ids
  security_group_id = module.network.lambda_security_group_id
  allowed_origins   = var.allowed_origins

  queue_arn            = module.messaging.queue_arn
  photos_bucket_arn    = module.storage.bucket_arn
  scheduler_role_arn   = module.messaging.scheduler_role_arn
  parameter_path_arn   = "arn:aws:ssm:${var.region}:${local.account_id}:parameter${local.parameter_prefix}"
  schedule_arn_pattern = "arn:aws:scheduler:${var.region}:${local.account_id}:schedule/${module.messaging.schedule_group_name}/*"

  worker_timeout_seconds = local.worker_timeout_seconds

  environment = {
    DB_URL                                     = module.database.jdbc_url
    DB_USERNAME                                = module.database.username
    DB_PASSWORD_VERSION                        = tostring(var.db_password_version) # 비밀번호를 바꾸면 람다도 새로 시작해 새 값을 읽게 한다.
    JOB_QUEUE_URL                              = module.messaging.queue_url
    JOB_QUEUE_ARN                              = module.messaging.queue_arn
    PHOTO_BUCKET                               = module.storage.bucket_name
    SCHEDULE_GROUP                             = module.messaging.schedule_group_name
    SCHEDULER_ROLE_ARN                         = module.messaging.scheduler_role_arn
    SPRING_CONFIG_IMPORT                       = "aws-parameterstore:${local.parameter_prefix}/"
    SPRING_DATASOURCE_HIKARI_MAXIMUM_POOL_SIZE = "2"
  }
}

module "monitoring" {
  source = "../../modules/monitoring"

  name           = local.name
  alert_email    = var.alert_email
  dlq_name       = module.messaging.dlq_name
  function_names = module.compute.function_names
  api_id         = module.compute.api_id
  db_identifier  = module.database.identifier
}
