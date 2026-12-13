terraform {
  required_providers {
    aws = {
      source = "hashicorp/aws"
    }
    random = {
      source = "hashicorp/random"
    }
  }
}

locals {
  # Для Aurora та сама СУБД має інший engine
  aurora_engines   = { postgres = "aurora-postgresql", mysql = "aurora-mysql" }
  default_versions = { postgres = "17", mysql = "8.0" }
  default_ports    = { postgres = 5432, mysql = 3306 }

  engine         = var.use_aurora ? local.aurora_engines[var.engine] : var.engine
  engine_version = coalesce(var.engine_version, local.default_versions[var.engine])
  port           = coalesce(var.port, local.default_ports[var.engine])

  # db.t3.micro входить у Free Tier, але Aurora його не підтримує; найменший клас Aurora — db.t4g.medium
  instance_class = coalesce(var.instance_class, var.use_aurora ? "db.t4g.medium" : "db.t3.micro")
  is_serverless  = local.instance_class == "db.serverless"

  # Сімейство parameter group: postgres17, aurora-postgresql17, mysql8.0, aurora-mysql8.0
  family      = coalesce(var.parameter_group_family, data.aws_rds_engine_version.this.parameter_group_family)
  family_slug = replace(local.family, ".", "-")

  # Базові параметри. У MySQL немає log_statement і work_mem, тому беруться найближчі аналоги:
  # slow_query_log (журнал запитів) і sort_buffer_size (пам'ять на сортування в межах запиту)
  default_parameters = {
    postgres = {
      max_connections = "100"  # статичний параметр, діє після перезавантаження
      log_statement   = "ddl"  # журналювати CREATE/ALTER/DROP
      work_mem        = "4096" # КБ на одну операцію сортування або хешування
    }
    mysql = {
      max_connections  = "100"
      slow_query_log   = "1"
      sort_buffer_size = "262144" # байти
    }
  }
  parameters = merge(local.default_parameters[var.engine], var.parameters)

  # Статичні параметри PostgreSQL застосовуються лише після перезавантаження (apply_method = pending-reboot),
  # решта — одразу. У MySQL max_connections динамічний
  static_parameters = {
    postgres = ["max_connections", "shared_buffers", "max_worker_processes", "max_wal_senders", "max_locks_per_transaction", "max_prepared_transactions", "shared_preload_libraries", "wal_level"]
    mysql    = ["innodb_buffer_pool_instances", "innodb_log_buffer_size", "innodb_read_io_threads", "innodb_write_io_threads", "performance_schema"]
  }

  # Writer + readers: multi_az для Aurora означає щонайменше один reader для failover
  aurora_reader_count = max(var.aurora_replica_count, var.multi_az ? 1 : 0)

  master_password = var.password != null ? var.password : random_password.master[0].result

  tags = merge(var.tags, { Module = "rds" })
}

# Знаходить точну версію і сімейство parameter group для мажорної версії (17 → 17.x, postgres17)
data "aws_rds_engine_version" "this" {
  engine  = local.engine
  version = local.engine_version
  latest  = true
}

resource "random_password" "master" {
  count = var.password == null ? 1 : 0

  length           = 24
  special          = true
  override_special = "!#$%^&*()-_=+[]{}<>:?" # без /, @, " і пробілу, які RDS забороняє
}

# --- DB Subnet Group ---

resource "aws_db_subnet_group" "this" {
  name        = "${var.name}-subnet-group"
  description = "Subnets for database ${var.name}"
  subnet_ids  = var.subnet_ids

  tags = merge(local.tags, { Name = "${var.name}-subnet-group" })
}

# --- Security Group ---

resource "aws_security_group" "this" {
  name        = "${var.name}-sg"
  description = "Access to database ${var.name}"
  vpc_id      = var.vpc_id

  tags = merge(local.tags, { Name = "${var.name}-sg" })

  # Групу, підключену до бази, не можна видалити першою: спочатку створюється нова
  lifecycle {
    create_before_destroy = true
  }
}

resource "aws_vpc_security_group_ingress_rule" "cidr" {
  for_each = toset(var.allowed_cidr_blocks)

  security_group_id = aws_security_group.this.id
  description       = "DB port from ${each.value}"
  cidr_ipv4         = each.value
  ip_protocol       = "tcp"
  from_port         = local.port
  to_port           = local.port
}

# Ключі — індекси, бо ID груп можуть бути невідомі до apply
resource "aws_vpc_security_group_ingress_rule" "security_group" {
  for_each = { for i, id in var.allowed_security_group_ids : tostring(i) => id }

  security_group_id            = aws_security_group.this.id
  description                  = "DB port from security group"
  referenced_security_group_id = each.value
  ip_protocol                  = "tcp"
  from_port                    = local.port
  to_port                      = local.port
}

resource "aws_vpc_security_group_egress_rule" "all" {
  security_group_id = aws_security_group.this.id
  description       = "All outbound traffic"
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "-1"
}

# --- Parameter Group ---
# Для RDS підключається до інстансу, для Aurora — до кожного інстансу кластера.
# Cluster parameter group для Aurora описано в aurora.tf.

resource "aws_db_parameter_group" "this" {
  name        = "${var.name}-${local.family_slug}"
  family      = local.family
  description = "Parameters for ${var.name} (${local.family})"

  dynamic "parameter" {
    for_each = local.parameters

    content {
      name         = parameter.key
      value        = parameter.value
      apply_method = contains(local.static_parameters[var.engine], parameter.key) ? "pending-reboot" : "immediate"
    }
  }

  tags = local.tags

  # Під час зміни engine або версії нова група створюється до видалення старої
  lifecycle {
    create_before_destroy = true
  }
}
