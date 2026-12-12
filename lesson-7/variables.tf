variable "ecr_access_principal_arn" {
  description = "ARN ролі або користувача IAM з доступом до Docker-образів"
  type        = string
}

variable "kubernetes_version" {
  description = "Версія Kubernetes для EKS; null — поточна версія EKS за замовчуванням"
  type        = string
  default     = null
}
