# GitHub Actions가 AWS 키 없이 임시 권한을 받기 위한 설정.
# 2026-07-15 이후 만든 레포는 sub에 숫자 ID가 붙는다: repo:조직@조직ID/레포@레포ID:...
locals {
  infra_sub   = "repo:${var.github_org}@${var.github_org_id}/${var.infra_repository.name}@${var.infra_repository.id}"
  backend_sub = "repo:${var.github_org}@${var.github_org_id}/${var.backend_repository.name}@${var.backend_repository.id}"

  roles = {
    infra-pr       = ["${local.infra_sub}:pull_request"]
    infra-plan     = ["${local.infra_sub}:ref:refs/heads/main"]
    infra-apply    = ["${local.infra_sub}:environment:dev"]
    backend-deploy = ["${local.backend_sub}:ref:refs/heads/develop"]
  }

  state_bucket_arn = "arn:aws:s3:::${var.state_bucket}"
}

resource "aws_iam_openid_connect_provider" "github" {
  url            = "https://token.actions.githubusercontent.com"
  client_id_list = ["sts.amazonaws.com"]
}

data "aws_iam_policy_document" "assume" {
  for_each = local.roles

  statement {
    actions = ["sts:AssumeRoleWithWebIdentity"]

    principals {
      type        = "Federated"
      identifiers = [aws_iam_openid_connect_provider.github.arn]
    }

    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:aud"
      values   = ["sts.amazonaws.com"]
    }

    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:sub"
      values   = each.value
    }
  }
}

resource "aws_iam_role" "github" {
  for_each = local.roles

  name               = "${var.project}-github-${each.key}"
  assume_role_policy = data.aws_iam_policy_document.assume[each.key].json
}

# pr, plan: 읽기 전용. 고객 사진, 로그, 작업 메시지, LLM 키는 읽지 못하게 막는다.
# DB 비밀번호와 상태 파일은 plan에 필요해서 읽을 수 있다. 레포 쓰기 권한은 팀원에게만 준다.
resource "aws_iam_role_policy_attachment" "read_only" {
  for_each = toset(["infra-pr", "infra-plan"])

  role       = aws_iam_role.github[each.key].name
  policy_arn = "arn:aws:iam::aws:policy/ReadOnlyAccess"
}

data "aws_iam_policy_document" "deny_sensitive" {
  statement {
    sid       = "DenyPhotos"
    effect    = "Deny"
    actions   = ["s3:GetObject*"]
    resources = ["arn:aws:s3:::${var.project}-*-photos-*/*"]
  }

  statement {
    sid       = "DenyLlmKeys"
    effect    = "Deny"
    actions   = ["ssm:GetParameter*"]
    resources = ["arn:aws:ssm:*:*:parameter/${var.project}/*/app/LLM_*"]
  }

  # 경로로 한꺼번에 조회하면 위의 거부 규칙이 적용되지 않으므로 조회 자체를 막는다.
  statement {
    sid       = "DenyParameterPathReads"
    effect    = "Deny"
    actions   = ["ssm:GetParametersByPath"]
    resources = ["*"]
  }

  statement {
    sid    = "DenyLogsAndMessages"
    effect = "Deny"
    actions = [
      "logs:FilterLogEvents",
      "logs:GetLogEvents",
      "logs:StartLiveTail",
      "logs:StartQuery",
      "sqs:ReceiveMessage",
    ]
    resources = ["*"]
  }
}

resource "aws_iam_role_policy" "deny_sensitive" {
  for_each = toset(["infra-pr", "infra-plan"])

  name   = "deny-sensitive"
  role   = aws_iam_role.github[each.key].id
  policy = data.aws_iam_policy_document.deny_sensitive.json
}

# plan 파일은 main에서 실행된 작업만 저장할 수 있다. PR 작업이 승인 대기 중인 plan을 바꾸지 못한다.
data "aws_iam_policy_document" "save_plan" {
  statement {
    actions   = ["s3:PutObject"]
    resources = ["${local.state_bucket_arn}/plans/*"]
  }
}

resource "aws_iam_role_policy" "save_plan" {
  name   = "save-plan"
  role   = aws_iam_role.github["infra-plan"].id
  policy = data.aws_iam_policy_document.save_plan.json
}

# apply: IAM까지 만들어야 해서 관리자 권한. 승인이 필요한 GitHub 환경(dev)에서만 받을 수 있다.
resource "aws_iam_role_policy_attachment" "apply_admin" {
  role       = aws_iam_role.github["infra-apply"].name
  policy_arn = "arn:aws:iam::aws:policy/AdministratorAccess"
}

# backend: 이미지 올리기와 람다 버전 교체만 가능
data "aws_iam_policy_document" "backend" {
  statement {
    actions   = ["ecr:GetAuthorizationToken"]
    resources = ["*"]
  }

  statement {
    actions = [
      "ecr:BatchCheckLayerAvailability",
      "ecr:BatchGetImage",
      "ecr:CompleteLayerUpload",
      "ecr:DescribeImages",
      "ecr:GetDownloadUrlForLayer",
      "ecr:InitiateLayerUpload",
      "ecr:PutImage",
      "ecr:UploadLayerPart",
    ]
    resources = [aws_ecr_repository.backend.arn]
  }

  statement {
    actions = [
      "lambda:GetAlias",
      "lambda:GetFunction",
      "lambda:GetFunctionConfiguration",
      "lambda:PublishVersion",
      "lambda:UpdateAlias",
      "lambda:UpdateFunctionCode",
    ]
    resources = [for name in ["api", "worker"] :
      "arn:aws:lambda:${var.region}:${data.aws_caller_identity.current.account_id}:function:${var.project}-dev-${name}*"
    ]
  }
}

resource "aws_iam_role_policy" "backend" {
  name   = "deploy"
  role   = aws_iam_role.github["backend-deploy"].id
  policy = data.aws_iam_policy_document.backend.json
}
