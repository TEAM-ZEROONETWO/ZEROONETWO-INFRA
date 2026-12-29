output "app_subnet_ids" {
  value = aws_subnet.app[*].id
}

output "db_subnet_ids" {
  value = aws_subnet.db[*].id
}

output "lambda_security_group_id" {
  value = aws_security_group.lambda.id
}

output "db_security_group_id" {
  value = aws_security_group.db.id
}
