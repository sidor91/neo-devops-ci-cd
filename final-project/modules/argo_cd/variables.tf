variable "namespace" {
  description = "Namespace для Argo CD"
  type        = string
  default     = "argocd"
}

variable "chart_version" {
  description = "Версія Helm-чарта argo/argo-cd"
  type        = string
  default     = "10.20.12"
}

variable "app_name" {
  description = "Назва Argo CD Application і Helm-релізу застосунку"
  type        = string
}

variable "app_namespace" {
  description = "Namespace, у який Argo CD розгортає застосунок"
  type        = string
}

variable "app_repo_url" {
  description = "GitOps-репозиторій із Helm-чартом застосунку"
  type        = string
}

variable "app_target_revision" {
  description = "Гілка або тег GitOps-репозиторію"
  type        = string
  default     = "main"
}

variable "app_path" {
  description = "Шлях до Helm-чарта в GitOps-репозиторії"
  type        = string
}

variable "image_repository" {
  description = "URL репозиторію ECR, передається в чарт як image.repository"
  type        = string
}

variable "db_host" {
  description = "Адреса бази даних (endpoint Amazon RDS без порту)"
  type        = string
}

variable "db_port" {
  description = "Порт бази даних"
  type        = number
  default     = 5432
}

variable "db_name" {
  description = "Назва бази даних застосунку"
  type        = string
}

variable "db_username" {
  description = "Користувач бази даних"
  type        = string
}

variable "db_password" {
  description = "Пароль користувача бази даних; потрапляє лише в Kubernetes Secret застосунку"
  type        = string
  sensitive   = true
}
