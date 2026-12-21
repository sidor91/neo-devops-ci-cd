# Aurora Cluster: створюється, коли use_aurora = true.
# Кластер зберігає дані й спільні налаштування, а запити обслуговують інстанси: один writer і readers за потреби.

# Параметри рівня кластера (наприклад, rds.force_ssl). Базові параметри
# max_connections, log_statement, work_mem задає parameter group інстансів із shared.tf.
resource "aws_rds_cluster_parameter_group" "this" {
  count = var.use_aurora ? 1 : 0

  name        = "${var.name}-cluster-${local.family_slug}"
  family      = local.family
  description = "Cluster parameters for ${var.name} (${local.family})"

  dynamic "parameter" {
    for_each = var.cluster_parameters

    content {
      name         = parameter.key
      value        = parameter.value
      apply_method = "pending-reboot"
    }
  }

  tags = local.tags

  lifecycle {
    create_before_destroy = true
  }
}

resource "aws_rds_cluster" "this" {
  count = var.use_aurora ? 1 : 0

  cluster_identifier = var.name
  engine             = local.engine
  engine_version     = data.aws_rds_engine_version.this.version_actual
  engine_mode        = "provisioned"

  database_name   = var.db_name
  master_username = var.username
  master_password = local.master_password
  port            = local.port

  db_subnet_group_name            = aws_db_subnet_group.this.name
  vpc_security_group_ids          = [aws_security_group.this.id]
  db_cluster_parameter_group_name = aws_rds_cluster_parameter_group.this[0].name
  storage_encrypted               = var.storage_encrypted

  backup_retention_period   = var.backup_retention_period
  copy_tags_to_snapshot     = true
  deletion_protection       = var.deletion_protection
  skip_final_snapshot       = var.skip_final_snapshot
  final_snapshot_identifier = var.skip_final_snapshot ? null : "${var.name}-final"
  apply_immediately         = var.apply_immediately

  # Aurora Serverless v2: інстанси класу db.serverless масштабуються в цих межах
  dynamic "serverlessv2_scaling_configuration" {
    for_each = local.is_serverless ? [1] : []

    content {
      min_capacity = var.serverless_min_capacity
      max_capacity = var.serverless_max_capacity
    }
  }

  tags = merge(local.tags, { Name = var.name })
}

# Writer створюється першим, тому саме він стає основним інстансом кластера
resource "aws_rds_cluster_instance" "writer" {
  count = var.use_aurora ? 1 : 0

  identifier         = "${var.name}-writer"
  cluster_identifier = aws_rds_cluster.this[0].id
  engine             = aws_rds_cluster.this[0].engine
  engine_version     = aws_rds_cluster.this[0].engine_version
  instance_class     = local.instance_class

  db_subnet_group_name    = aws_db_subnet_group.this.name
  db_parameter_group_name = aws_db_parameter_group.this.name
  publicly_accessible     = var.publicly_accessible
  promotion_tier          = 0
  apply_immediately       = var.apply_immediately

  tags = merge(local.tags, { Name = "${var.name}-writer", Role = "writer" })
}

resource "aws_rds_cluster_instance" "reader" {
  count = var.use_aurora ? local.aurora_reader_count : 0

  identifier         = "${var.name}-reader-${count.index + 1}"
  cluster_identifier = aws_rds_cluster.this[0].id
  engine             = aws_rds_cluster.this[0].engine
  engine_version     = aws_rds_cluster.this[0].engine_version
  instance_class     = local.instance_class

  db_subnet_group_name    = aws_db_subnet_group.this.name
  db_parameter_group_name = aws_db_parameter_group.this.name
  publicly_accessible     = var.publicly_accessible
  promotion_tier          = 1
  apply_immediately       = var.apply_immediately

  tags = merge(local.tags, { Name = "${var.name}-reader-${count.index + 1}", Role = "reader" })

  depends_on = [aws_rds_cluster_instance.writer]
}
