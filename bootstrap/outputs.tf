output "github_role_arns" {
  description = "각 레포의 Actions secret에 등록할 값"
  value       = { for key, role in aws_iam_role.github : key => role.arn }
}

output "ecr_repository_name" {
  value = aws_ecr_repository.backend.name
}
