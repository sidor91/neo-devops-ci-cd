variable "namespace" {
  description = "Namespace для Argo CD"
  type        = string
  default     = "argocd"
}

variable "chart_version" {
  description = "Версія Helm-чарта argo/argo-cd"
  type        = string
  default     = "10.20.9"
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
