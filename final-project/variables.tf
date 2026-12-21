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
  default     = "final-project"
}

variable "gitops_repo_url" {
  description = "GitOps-репозиторій із Helm-чартом, за яким стежить Argo CD"
  type        = string
  default     = "https://github.com/sidor91/neo-devops-gitops.git"
}

variable "eks_instance_types" {
  description = "Типи EC2-інстансів для нод EKS"
  type        = list(string)
  default     = ["c7i-flex.large"]
}

variable "eks_desired_size" {
  description = "Початкова кількість нод EKS (далі нею керує Cluster Autoscaler)"
  type        = number
  default     = 3
}

variable "eks_min_size" {
  description = "Мінімальна кількість нод EKS"
  type        = number
  default     = 2
}

variable "eks_max_size" {
  description = "Максимальна кількість нод EKS"
  type        = number
  default     = 4
}

variable "use_aurora" {
  description = "true — Aurora Cluster з writer, false — звичайний інстанс RDS"
  type        = bool
  default     = false
}

variable "db_engine" {
  description = "СУБД: postgres або mysql (для Aurora — aurora-postgresql або aurora-mysql відповідно)"
  type        = string
  default     = "postgres"
}

variable "db_engine_version" {
  description = "Версія СУБД; null — 17 для postgres і 8.0 для mysql"
  type        = string
  default     = null
}

variable "db_instance_class" {
  description = "Клас інстансу бази; null — db.t3.micro для RDS і db.t4g.medium для Aurora"
  type        = string
  default     = null
}

variable "db_multi_az" {
  description = "Multi-AZ для RDS або reader у кластері Aurora"
  type        = bool
  default     = false
}
