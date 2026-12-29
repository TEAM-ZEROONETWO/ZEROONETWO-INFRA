# 같은 이미지를 API용과 작업 처리용 람다 두 개로 실행한다.
locals {
  functions = {
    api = {
      memory  = var.api_memory_mb
      timeout = 29
      environment = {
        SPRING_PROFILES_ACTIVE = "aws,api"
      }
    }
    worker = {
      memory  = var.worker_memory_mb
      timeout = var.worker_timeout_seconds
      environment = {
        SPRING_PROFILES_ACTIVE     = "aws,worker"
        AWS_LWA_PASS_THROUGH_PATH  = "/internal/events"
        AWS_LWA_ERROR_STATUS_CODES = "400-599"
      }
    }
  }
}

resource "aws_cloudwatch_log_group" "lambda" {
  for_each = local.functions

  name              = "/aws/lambda/${var.name}-${each.key}"
  retention_in_days = 14
}

resource "aws_lambda_function" "this" {
  for_each = local.functions

  function_name = "${var.name}-${each.key}"
  role          = aws_iam_role.lambda[each.key].arn
  package_type  = "Image"
  image_uri     = var.initial_image_uri
  architectures = ["arm64"]
  memory_size   = each.value.memory
  timeout       = each.value.timeout
  publish       = true

  vpc_config {
    subnet_ids         = var.subnet_ids
    security_group_ids = [var.security_group_id]
  }

  environment {
    # 앱 시작이 람다의 초기화 제한(10초)을 넘어도 처음부터 다시 시작하지 않게 한다.
    variables = merge({ AWS_LWA_ASYNC_INIT = "true" }, var.environment, each.value.environment)
  }

  snap_start {
    apply_on = var.snap_start_enabled ? "PublishedVersions" : "None"
  }

  # 앱 버전은 백엔드 레포의 CD가 바꾼다.
  lifecycle {
    ignore_changes = [image_uri]
  }

  depends_on = [
    aws_cloudwatch_log_group.lambda,
    aws_iam_role_policy_attachment.vpc,
    aws_iam_role_policy.app,
  ]
}

resource "aws_lambda_alias" "live" {
  for_each = local.functions

  name             = "live"
  function_name    = aws_lambda_function.this[each.key].function_name
  function_version = aws_lambda_function.this[each.key].version

  # 배포와 되돌리기가 이 값을 바꾼다.
  lifecycle {
    ignore_changes = [function_version]
  }
}

resource "aws_lambda_event_source_mapping" "jobs" {
  event_source_arn        = var.queue_arn
  function_name           = aws_lambda_alias.live["worker"].arn
  batch_size              = 1
  function_response_types = ["ReportBatchItemFailures"]

  # DB 연결과 LLM 호출량을 함께 제한한다.
  scaling_config {
    maximum_concurrency = var.worker_max_concurrency
  }
}
