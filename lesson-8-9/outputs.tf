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

output "eks_cluster_version" {
  description = "Версія Kubernetes у кластері EKS"
  value       = module.eks.cluster_version
}

output "kubeconfig_command" {
  description = "Команда для налаштування доступу kubectl"
  value       = module.eks.kubeconfig_command
}

output "jenkins_url_command" {
  description = "Команда, що виводить URL Jenkins"
  value       = module.jenkins.url_command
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

output "argocd_url_command" {
  description = "Команда, що виводить URL Argo CD"
  value       = module.argo_cd.url_command
}

output "argocd_admin_password" {
  description = "Початковий пароль admin в Argo CD (terraform output -raw argocd_admin_password)"
  value       = module.argo_cd.admin_password
  sensitive   = true
}
