variable "ecr_access_principal_arn" {
  description = "ARN ролі або користувача IAM з доступом до Docker-образів"
  type        = string
}

variable "kubernetes_version" {
  description = "Версія Kubernetes для EKS; null — поточна версія EKS за замовчуванням"
  type        = string
  default     = null
}

variable "github_username" {
  description = "Користувач GitHub, від імені якого Jenkins пушить у GitOps-репозиторій"
  type        = string
  default     = "sidor91"
}

variable "github_token" {
  description = "GitHub fine-grained token з правом Contents: Read and write на GitOps-репозиторій"
  type        = string
  sensitive   = true
}

variable "source_repo_url" {
  description = "Репозиторій із кодом Django і Jenkinsfile"
  type        = string
  default     = "https://github.com/sidor91/neo-devops-ci-cd.git"
}

variable "source_branch" {
  description = "Гілка репозиторію з кодом, яку збирає Jenkins"
  type        = string
  default     = "lesson-8-9"
}

variable "gitops_repo_url" {
  description = "GitOps-репозиторій із Helm-чартом, за яким стежить Argo CD"
  type        = string
  default     = "https://github.com/sidor91/neo-devops-gitops.git"
}
