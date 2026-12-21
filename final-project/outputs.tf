output "s3_bucket_name" {
  description = "Назва S3-бакета для стейтів"
  value       = module.s3_backend.s3_bucket_name
}

output "s3_bucket_url" {
  description = "URL S3-бакета для стейтів"
  value       = module.s3_backend.s3_bucket_url
}

output "dynamodb_table_name" {
  description = "Назва таблиці DynamoDB для блокування стейтів"
  value       = module.s3_backend.dynamodb_table_name
}

output "vpc_id" {
  description = "ID створеної VPC"
  value       = module.vpc.vpc_id
}

output "public_subnets" {
  description = "Список ID публічних підмереж"
  value       = module.vpc.public_subnets
}

output "private_subnets" {
  description = "Список ID приватних підмереж"
  value       = module.vpc.private_subnets
}

output "internet_gateway_id" {
  description = "ID Internet Gateway"
  value       = module.vpc.internet_gateway_id
}

output "ecr_repository_url" {
  description = "URL репозиторію ECR для Docker-образів"
  value       = module.ecr.repository_url
}

output "ecr_repository_name" {
  description = "Назва репозиторію ECR"
  value       = module.ecr.repository_name
}

output "eks_cluster_name" {
  description = "Назва кластера EKS"
  value       = module.eks.cluster_name
}

output "eks_cluster_endpoint" {
  description = "API endpoint кластера EKS"
  value       = module.eks.cluster_endpoint
}

output "eks_cluster_security_group_id" {
  description = "Security group кластера EKS (єдине джерело, якому відкрито порт бази)"
  value       = module.eks.cluster_security_group_id
}

output "eks_cluster_version" {
  description = "Версія Kubernetes у кластері EKS"
  value       = module.eks.cluster_version
}

output "kubeconfig_command" {
  description = "Команда для налаштування доступу kubectl"
  value       = module.eks.kubeconfig_command
}

output "jenkins_port_forward_command" {
  description = "Доступ до Jenkins: http://localhost:8080"
  value       = module.jenkins.port_forward_command
}

output "jenkins_admin_username" {
  description = "Логін адміністратора Jenkins"
  value       = module.jenkins.admin_username
}

output "jenkins_admin_password" {
  description = "Пароль адміністратора Jenkins (terraform output -raw jenkins_admin_password)"
  value       = module.jenkins.admin_password
  sensitive   = true
}

output "argocd_port_forward_command" {
  description = "Доступ до Argo CD: https://localhost:8081"
  value       = module.argo_cd.port_forward_command
}

output "argocd_admin_password" {
  description = "Початковий пароль admin в Argo CD (terraform output -raw argocd_admin_password)"
  value       = module.argo_cd.admin_password
  sensitive   = true
}

output "db_type" {
  description = "Тип бази: rds або aurora"
  value       = module.rds.type
}

output "db_identifier" {
  description = "Ідентифікатор інстансу RDS або кластера Aurora"
  value       = module.rds.identifier
}

output "db_engine" {
  description = "Engine і точна версія бази"
  value       = "${module.rds.engine} ${module.rds.engine_version}"
}

output "db_instance_class" {
  description = "Клас інстансу бази"
  value       = module.rds.instance_class
}

output "db_endpoint" {
  description = "Адреса бази для запису"
  value       = module.rds.endpoint
}

output "db_reader_endpoint" {
  description = "Адреса бази для читання"
  value       = module.rds.reader_endpoint
}

output "db_port" {
  description = "Порт бази"
  value       = module.rds.port
}

output "db_name" {
  description = "Назва бази даних"
  value       = module.rds.db_name
}

output "db_username" {
  description = "Головний користувач бази"
  value       = module.rds.username
}

output "db_password" {
  description = "Пароль головного користувача (terraform output -raw db_password)"
  value       = module.rds.password
  sensitive   = true
}

output "db_security_group_id" {
  description = "Security group бази"
  value       = module.rds.security_group_id
}

output "db_subnet_group_name" {
  description = "DB Subnet Group"
  value       = module.rds.subnet_group_name
}

output "db_parameter_group_name" {
  description = "Parameter group з max_connections, log_statement, work_mem"
  value       = module.rds.parameter_group_name
}

output "db_cluster_parameter_group_name" {
  description = "Cluster parameter group Aurora (null для RDS)"
  value       = module.rds.cluster_parameter_group_name
}

output "grafana_port_forward_command" {
  description = "Доступ до Grafana: http://localhost:3000"
  value       = module.monitoring.grafana_port_forward_command
}

output "grafana_admin_username" {
  description = "Логін адміністратора Grafana"
  value       = module.monitoring.grafana_admin_username
}

output "grafana_admin_password" {
  description = "Пароль адміністратора Grafana (terraform output -raw grafana_admin_password)"
  value       = module.monitoring.grafana_admin_password
  sensitive   = true
}

output "prometheus_port_forward_command" {
  description = "Доступ до Prometheus: http://localhost:9090"
  value       = module.monitoring.prometheus_port_forward_command
}

output "django_url_command" {
  description = "Команда, що виводить публічну адресу застосунку Django (LoadBalancer)"
  value       = "echo \"http://$(kubectl get svc django-app -n django-app -o jsonpath='{.status.loadBalancer.ingress[0].hostname}')\""
}
