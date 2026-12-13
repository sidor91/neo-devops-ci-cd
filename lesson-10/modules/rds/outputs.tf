output "type" {
  description = "Що створено: aurora або rds"
  value       = one(aws_rds_cluster.this[*].id) != null ? "aurora" : (one(aws_db_instance.this[*].id) != null ? "rds" : null)
}

output "identifier" {
  description = "Ідентифікатор кластера Aurora або інстансу RDS"
  value       = var.use_aurora ? one(aws_rds_cluster.this[*].cluster_identifier) : one(aws_db_instance.this[*].identifier)
}

output "arn" {
  description = "ARN кластера Aurora або інстансу RDS"
  value       = var.use_aurora ? one(aws_rds_cluster.this[*].arn) : one(aws_db_instance.this[*].arn)
}

output "endpoint" {
  description = "Адреса для запису: writer endpoint кластера Aurora або адреса інстансу RDS (без порту)"
  value       = var.use_aurora ? one(aws_rds_cluster.this[*].endpoint) : one(aws_db_instance.this[*].address)
}

output "reader_endpoint" {
  description = "Адреса для читання: reader endpoint Aurora; для RDS — та сама адреса інстансу"
  value       = var.use_aurora ? one(aws_rds_cluster.this[*].reader_endpoint) : one(aws_db_instance.this[*].address)
}

output "port" {
  description = "Порт бази даних"
  value       = var.use_aurora ? one(aws_rds_cluster.this[*].port) : one(aws_db_instance.this[*].port)
}

output "engine" {
  description = "Engine бази: postgres, mysql, aurora-postgresql або aurora-mysql"
  value       = var.use_aurora ? one(aws_rds_cluster.this[*].engine) : one(aws_db_instance.this[*].engine)
}

output "engine_version" {
  description = "Точна версія СУБД, яку запустив AWS"
  value       = var.use_aurora ? one(aws_rds_cluster.this[*].engine_version_actual) : one(aws_db_instance.this[*].engine_version_actual)
}

output "instance_class" {
  description = "Клас інстансу (інстансів) бази"
  value       = var.use_aurora ? one(aws_rds_cluster_instance.writer[*].instance_class) : one(aws_db_instance.this[*].instance_class)
}

output "db_name" {
  description = "Назва бази даних"
  value       = var.use_aurora ? one(aws_rds_cluster.this[*].database_name) : one(aws_db_instance.this[*].db_name)
}

output "username" {
  description = "Ім'я головного користувача"
  value       = var.use_aurora ? one(aws_rds_cluster.this[*].master_username) : one(aws_db_instance.this[*].username)
}

output "password" {
  description = "Пароль головного користувача"
  value       = local.master_password
  sensitive   = true
}

output "security_group_id" {
  description = "ID security group бази"
  value       = aws_security_group.this.id
}

output "subnet_group_name" {
  description = "Назва DB Subnet Group"
  value       = aws_db_subnet_group.this.name
}

output "parameter_group_name" {
  description = "Назва DB parameter group з базовими параметрами"
  value       = aws_db_parameter_group.this.name
}

output "cluster_parameter_group_name" {
  description = "Назва cluster parameter group Aurora (null для RDS)"
  value       = one(aws_rds_cluster_parameter_group.this[*].name)
}

output "aurora_instance_ids" {
  description = "Ідентифікатори інстансів Aurora: спочатку writer, потім readers (порожньо для RDS)"
  value       = concat(aws_rds_cluster_instance.writer[*].identifier, aws_rds_cluster_instance.reader[*].identifier)
}
