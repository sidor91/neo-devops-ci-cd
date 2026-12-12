# Звичайний інстанс RDS: створюється, коли use_aurora = false

resource "aws_db_instance" "this" {
  count = var.use_aurora ? 0 : 1

  identifier = var.name
  engine     = local.engine
  # Мажорна версія (17) як префікс: RDS сам оновлює мінорні версії, і Terraform не бачить у цьому змін
  engine_version = local.engine_version
  instance_class = local.instance_class
  multi_az       = var.multi_az

  allocated_storage     = var.allocated_storage
  max_allocated_storage = var.max_allocated_storage
  storage_type          = var.storage_type
  storage_encrypted     = var.storage_encrypted

  db_name  = var.db_name
  username = var.username
  password = local.master_password
  port     = local.port

  db_subnet_group_name   = aws_db_subnet_group.this.name
  vpc_security_group_ids = [aws_security_group.this.id]
  parameter_group_name   = aws_db_parameter_group.this.name
  publicly_accessible    = var.publicly_accessible

  backup_retention_period   = var.backup_retention_period
  copy_tags_to_snapshot     = true
  deletion_protection       = var.deletion_protection
  skip_final_snapshot       = var.skip_final_snapshot
  final_snapshot_identifier = var.skip_final_snapshot ? null : "${var.name}-final"
  apply_immediately         = var.apply_immediately

  tags = merge(local.tags, { Name = var.name })
}
