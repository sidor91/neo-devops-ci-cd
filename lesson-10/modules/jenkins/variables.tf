variable "cluster_name" {
  description = "Назва кластера EKS"
  type        = string
}

variable "namespace" {
  description = "Namespace для Jenkins"
  type        = string
  default     = "jenkins"
}

variable "chart_version" {
  description = "Версія Helm-чарта jenkins/jenkins"
  type        = string
  default     = "5.15.5"
}

variable "storage_class" {
  description = "StorageClass для тому Jenkins"
  type        = string
}

variable "agent_service_account" {
  description = "ServiceAccount подів-агентів, який отримує права на push в ECR"
  type        = string
  default     = "jenkins-agent"
}

variable "ecr_repository_arn" {
  description = "ARN репозиторію ECR, куди Kaniko пушить образи"
  type        = string
}

variable "ecr_repository_url" {
  description = "URL репозиторію ECR"
  type        = string
}

variable "github_username" {
  description = "Користувач GitHub для push у GitOps-репозиторій"
  type        = string
}

variable "github_token" {
  description = "GitHub token з правом запису в GitOps-репозиторій"
  type        = string
  sensitive   = true
}

variable "source_repo_url" {
  description = "Репозиторій із Dockerfile і Jenkinsfile"
  type        = string
}

variable "source_branch" {
  description = "Гілка, яку збирає pipeline"
  type        = string
}

variable "jenkinsfile_path" {
  description = "Шлях до Jenkinsfile у репозиторії"
  type        = string
}

variable "gitops_repo_url" {
  description = "GitOps-репозиторій із Helm-чартом"
  type        = string
}

variable "gitops_branch" {
  description = "Гілка GitOps-репозиторію, куди пушиться новий тег"
  type        = string
  default     = "main"
}

variable "gitops_values_file" {
  description = "Файл values.yaml у GitOps-репозиторії, де оновлюється image.tag"
  type        = string
}
