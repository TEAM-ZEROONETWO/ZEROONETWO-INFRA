# 비밀번호는 쓰기 전용 인자로 넘겨 Terraform 상태 파일에 남기지 않는다.
# 비밀번호를 바꾸거나 DB를 새로 만들 때는 password_version을 올려 DB와 Parameter Store를 함께 갱신한다.
ephemeral "random_password" "db" {
  length  = 32
  special = false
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
  password_wo         = ephemeral.random_password.db.result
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

resource "aws_ssm_parameter" "db_password" {
  name             = "${var.parameter_prefix}/DB_PASSWORD"
  type             = "SecureString"
  value_wo         = ephemeral.random_password.db.result
  value_wo_version = var.password_version

  # DB 생성이 실패했을 때 서로 다른 비밀번호가 남지 않게 한다.
  depends_on = [aws_db_instance.this]
}
