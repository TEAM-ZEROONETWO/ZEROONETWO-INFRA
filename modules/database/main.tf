# 비밀번호는 쓰기 전용 인자로 넘겨 Terraform 상태 파일에 남기지 않는다.
# Parameter Store에 먼저 저장하고 DB는 그 값을 읽는다. DB 생성이 실패해도 다시 실행하면 같은 비밀번호를 쓴다.
ephemeral "random_password" "db" {
  length  = 32
  special = false
}

resource "aws_ssm_parameter" "db_password" {
  name             = "${var.parameter_prefix}/DB_PASSWORD"
  type             = "SecureString"
  value_wo         = ephemeral.random_password.db.result
  value_wo_version = var.password_version
}

ephemeral "aws_ssm_parameter" "db_password" {
  arn = aws_ssm_parameter.db_password.arn

  # 비밀번호를 바꿀 때 이전 값을 읽지 않도록 저장이 끝난 뒤에 읽는다.
  depends_on = [aws_ssm_parameter.db_password]
}

resource "aws_db_subnet_group" "this" {
  name       = var.name
  subnet_ids = var.subnet_ids
}

resource "aws_db_instance" "this" {
  identifier     = var.name
  engine         = "postgres"
  engine_version = "17"
  instance_class = var.instance_class

  db_name             = var.db_name
  username            = var.username
  password_wo         = ephemeral.aws_ssm_parameter.db_password.value
  password_wo_version = var.password_version

  allocated_storage = 20
  storage_type      = "gp3"
  storage_encrypted = true

  db_subnet_group_name   = aws_db_subnet_group.this.name
  vpc_security_group_ids = [var.security_group_id]
  publicly_accessible    = false
  multi_az               = false

  backup_retention_period = var.backup_retention_days
  deletion_protection     = var.deletion_protection
  skip_final_snapshot     = !var.deletion_protection
  final_snapshot_identifier = (
    var.deletion_protection ? "${var.name}-final" : null
  )
}
