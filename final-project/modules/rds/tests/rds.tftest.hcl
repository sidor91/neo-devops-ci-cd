# Перевірка логіки модуля без доступу до AWS: terraform test (у каталозі modules/rds)

mock_provider "aws" {
  mock_data "aws_rds_engine_version" {
    defaults = {
      parameter_group_family = "postgres17"
      version_actual         = "17.6"
    }
  }
}

mock_provider "random" {}

variables {
  name       = "test-db"
  vpc_id     = "vpc-12345678"
  subnet_ids = ["subnet-aaaa1111", "subnet-bbbb2222"]
}

run "rds_postgres_by_default" {
  command = plan

  variables {
    allowed_cidr_blocks = ["10.0.0.0/16"]
  }

  assert {
    condition     = length(aws_db_instance.this) == 1 && length(aws_rds_cluster.this) == 0
    error_message = "use_aurora = false має створити один aws_db_instance і жодного кластера"
  }

  assert {
    condition     = aws_db_instance.this[0].engine == "postgres" && aws_db_instance.this[0].instance_class == "db.t3.micro"
    error_message = "За замовчуванням очікується postgres на db.t3.micro"
  }

  assert {
    condition     = aws_db_instance.this[0].port == 5432 && aws_db_instance.this[0].engine_version == "17"
    error_message = "Очікується порт 5432 і версія 17"
  }

  assert {
    condition     = toset([for p in aws_db_parameter_group.this.parameter : p.name]) == toset(["max_connections", "log_statement", "work_mem"])
    error_message = "Parameter group має містити max_connections, log_statement і work_mem"
  }

  assert {
    condition     = one([for p in aws_db_parameter_group.this.parameter : p.apply_method if p.name == "max_connections"]) == "pending-reboot"
    error_message = "Статичний max_connections має застосовуватися через pending-reboot"
  }

  assert {
    condition     = aws_db_subnet_group.this.name == "test-db-subnet-group" && length(aws_vpc_security_group_ingress_rule.cidr) == 1
    error_message = "Мають бути subnet group і правило доступу з CIDR"
  }

  assert {
    condition     = length(random_password.master) == 1
    error_message = "Без var.password модуль має згенерувати пароль"
  }
}

run "aurora_postgres" {
  command = plan

  variables {
    use_aurora = true
  }

  override_data {
    target = data.aws_rds_engine_version.this
    values = {
      parameter_group_family = "aurora-postgresql17"
      version_actual         = "17.6"
    }
  }

  assert {
    condition     = length(aws_db_instance.this) == 0 && length(aws_rds_cluster.this) == 1
    error_message = "use_aurora = true має створити кластер замість інстансу RDS"
  }

  assert {
    condition     = aws_rds_cluster.this[0].engine == "aurora-postgresql" && length(aws_rds_cluster_instance.writer) == 1 && length(aws_rds_cluster_instance.reader) == 0
    error_message = "Очікується кластер aurora-postgresql з одним writer"
  }

  assert {
    condition     = aws_rds_cluster_instance.writer[0].instance_class == "db.t4g.medium"
    error_message = "Для Aurora клас за замовчуванням — db.t4g.medium"
  }

  assert {
    condition     = length(aws_rds_cluster_parameter_group.this) == 1 && aws_db_parameter_group.this.family == "aurora-postgresql17"
    error_message = "Для Aurora потрібні cluster parameter group і DB parameter group сімейства aurora-postgresql17"
  }
}

run "aurora_multi_az_adds_reader" {
  command = plan

  variables {
    use_aurora = true
    multi_az   = true
  }

  assert {
    condition     = length(aws_rds_cluster_instance.reader) == 1
    error_message = "multi_az для Aurora має додати reader"
  }
}

run "aurora_serverless" {
  command = plan

  variables {
    use_aurora     = true
    instance_class = "db.serverless"
  }

  assert {
    condition     = length(aws_rds_cluster.this[0].serverlessv2_scaling_configuration) == 1
    error_message = "db.serverless має ввімкнути serverlessv2_scaling_configuration"
  }
}

run "mysql_parameters" {
  command = plan

  variables {
    engine     = "mysql"
    password   = "S3cretPassw0rd"
    parameters = { max_connections = "200" }
  }

  override_data {
    target = data.aws_rds_engine_version.this
    values = {
      parameter_group_family = "mysql8.0"
      version_actual         = "8.0.43"
    }
  }

  assert {
    condition     = aws_db_instance.this[0].port == 3306 && aws_db_instance.this[0].engine_version == "8.0"
    error_message = "Для mysql очікується порт 3306 і версія 8.0"
  }

  assert {
    condition     = one([for p in aws_db_parameter_group.this.parameter : p.value if p.name == "max_connections"]) == "200"
    error_message = "var.parameters має перевизначати базові параметри"
  }

  assert {
    condition     = aws_db_parameter_group.this.name == "test-db-mysql8-0" && length(random_password.master) == 0
    error_message = "Очікується група test-db-mysql8-0 і пароль із var.password"
  }
}

run "serverless_requires_aurora" {
  command = plan

  variables {
    instance_class = "db.serverless"
  }

  expect_failures = [var.instance_class]
}
