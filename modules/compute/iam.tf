data "aws_iam_policy_document" "assume" {
  statement {
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["lambda.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "lambda" {
  for_each = local.functions

  name               = "${var.name}-${each.key}"
  assume_role_policy = data.aws_iam_policy_document.assume.json
}

resource "aws_iam_role_policy_attachment" "vpc" {
  for_each = local.functions

  role       = aws_iam_role.lambda[each.key].name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSLambdaVPCAccessExecutionRole"
}

data "aws_iam_policy_document" "app" {
  for_each = local.functions

  # 로그 그룹은 Terraform만 만든다. 람다가 만들면 삭제 후 다시 만들 때 충돌한다.
  statement {
    sid       = "DenyCreateLogGroup"
    effect    = "Deny"
    actions   = ["logs:CreateLogGroup"]
    resources = ["*"]
  }

  statement {
    sid       = "ReadParameters"
    actions   = ["ssm:GetParametersByPath"]
    resources = [var.parameter_path_arn, "${var.parameter_path_arn}/*"]
  }

  statement {
    sid       = "SendJobs"
    actions   = ["sqs:SendMessage"]
    resources = [var.queue_arn]
  }

  statement {
    sid       = "ManageFollowUpSchedules"
    actions   = ["scheduler:CreateSchedule", "scheduler:DeleteSchedule", "scheduler:GetSchedule", "scheduler:UpdateSchedule"]
    resources = [var.schedule_arn_pattern]
  }

  statement {
    sid       = "PassSchedulerRole"
    actions   = ["iam:PassRole"]
    resources = [var.scheduler_role_arn]
  }

  # 업로드 URL은 API만 발급하고, 워커는 사진을 읽기만 한다.
  statement {
    sid       = "Photos"
    actions   = each.key == "api" ? ["s3:GetObject", "s3:PutObject"] : ["s3:GetObject"]
    resources = ["${var.photos_bucket_arn}/*"]
  }

  dynamic "statement" {
    for_each = each.key == "worker" ? [1] : []

    content {
      sid       = "ConsumeJobs"
      actions   = ["sqs:ReceiveMessage", "sqs:DeleteMessage", "sqs:GetQueueAttributes"]
      resources = [var.queue_arn]
    }
  }
}

resource "aws_iam_role_policy" "app" {
  for_each = local.functions

  name   = "app"
  role   = aws_iam_role.lambda[each.key].id
  policy = data.aws_iam_policy_document.app[each.key].json
}
