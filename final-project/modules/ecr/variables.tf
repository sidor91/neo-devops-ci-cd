variable "ecr_name" {
  description = "Назва приватного репозиторію ECR"
  type        = string
}

variable "scan_on_push" {
  description = "Сканувати образи після завантаження в репозиторій"
  type        = bool
}

variable "access_principal_arn" {
  description = "ARN ролі або користувача IAM з доступом до Docker-образів"
  type        = string

  validation {
    condition     = can(regex("^arn:[^:]+:iam::[0-9]{12}:(role|user)/.+$", var.access_principal_arn))
    error_message = "Укажіть ARN конкретної ролі або користувача IAM."
  }
}

variable "force_delete" {
  description = "Дозволити видалення репозиторію разом з образами"
  type        = bool
  default     = false
}
