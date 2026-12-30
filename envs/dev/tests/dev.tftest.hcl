# AWS 계정 없이 실행되는 검사. 실제 자원은 만들지 않는다.
# 가짜 provider(mock_provider)는 비밀번호를 읽는 ephemeral 자원을 지원하지 않아, 실제 provider로 plan까지만 만든다.
provider "aws" {
  region                      = "ap-northeast-2"
  access_key                  = "test"
  secret_key                  = "test"
  skip_credentials_validation = true
  skip_metadata_api_check     = true
  skip_requesting_account_id  = true
}

override_data {
  target = data.aws_caller_identity.current
  values = {
    account_id = "123456789012"
  }
}

override_data {
  target = data.aws_ecr_repository.backend
  values = {
    repository_url = "123456789012.dkr.ecr.ap-northeast-2.amazonaws.com/zeroonetwo-backend"
  }
}

override_data {
  target = module.network.data.aws_availability_zones.available
  values = {
    names = ["ap-northeast-2a", "ap-northeast-2b", "ap-northeast-2c"]
  }
}

variables {
  alert_email       = "test@example.com"
  initial_image_tag = "test"
  allowed_origins   = ["http://localhost:3000"]
}

run "plan" {
  command = plan

  assert {
    condition     = output.function_names["api"] == "zeroonetwo-dev-api"
    error_message = "백엔드 CD가 쓰는 람다 이름이 바뀌었습니다."
  }
}

run "database_is_private" {
  command = plan

  module {
    source = "../../modules/database"
  }

  variables {
    name              = "test"
    subnet_ids        = ["subnet-a", "subnet-b"]
    security_group_id = "sg-test"
    parameter_prefix  = "/test/app"
  }

  assert {
    condition     = aws_db_instance.this.publicly_accessible == false && aws_db_instance.this.storage_encrypted
    error_message = "DB는 비공개이고 암호화되어 있어야 합니다."
  }
}

run "photos_are_private" {
  command = plan

  module {
    source = "../../modules/storage"
  }

  variables {
    bucket_name = "test-photos"
  }

  assert {
    condition = alltrue([
      aws_s3_bucket_public_access_block.photos.block_public_acls,
      aws_s3_bucket_public_access_block.photos.block_public_policy,
      aws_s3_bucket_public_access_block.photos.ignore_public_acls,
      aws_s3_bucket_public_access_block.photos.restrict_public_buckets,
    ])
    error_message = "사진 버킷은 공개될 수 없습니다."
  }
}
