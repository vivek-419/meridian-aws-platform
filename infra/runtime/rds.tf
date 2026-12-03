resource "aws_db_subnet_group" "main" {
  name       = "meridian-rds-subnets"
  subnet_ids = aws_subnet.isolated[*].id
}

resource "aws_db_parameter_group" "pg16" {
  name   = "meridian-pg16-ssl"
  family = "postgres16"

  parameter {
    name  = "rds.force_ssl"
    value = "1"
  }
}

#checkov:skip=CKV_AWS_157:Single-AZ db.t4g.micro required by $20-30 demo cost guardrail
#checkov:skip=CKV_AWS_161:IAM auth not needed; Secrets Manager master password rotation used
#checkov:skip=CKV_AWS_118:Enhanced monitoring omitted to stay within cost guardrail
#checkov:skip=CKV_AWS_129:CloudWatch log exports omitted to stay within cost guardrail
#checkov:skip=CKV_AWS_293:Deletion protection off in demo mode for clean ephemeral teardown
resource "aws_db_instance" "main" {
  identifier                  = "meridian-pg"
  engine                      = "postgres"
  engine_version              = "16"
  instance_class              = "db.t4g.micro"
  allocated_storage           = 20
  storage_type                = "gp3"
  storage_encrypted           = true
  kms_key_id                  = local.kms_key_arn
  db_name                     = "meridian"
  username                    = "meridian"
  manage_master_user_password = true
  db_subnet_group_name        = aws_db_subnet_group.main.name
  vpc_security_group_ids      = [aws_security_group.rds.id]
  parameter_group_name        = aws_db_parameter_group.pg16.name
  publicly_accessible         = false
  multi_az                    = false
  backup_retention_period     = 1
  auto_minor_version_upgrade  = true
  deletion_protection         = false
  skip_final_snapshot         = true
}
