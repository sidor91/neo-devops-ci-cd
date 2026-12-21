variable "cluster_name" {
  description = "Назва кластера EKS"
  type        = string
}

variable "kubernetes_version" {
  description = "Версія Kubernetes; null — поточна версія EKS за замовчуванням"
  type        = string
  default     = null
}

variable "subnet_ids" {
  description = "Підмережі VPC для control plane кластера"
  type        = list(string)
}

variable "node_subnet_ids" {
  description = "Підмережі VPC для робочих нод"
  type        = list(string)
}

variable "instance_types" {
  description = "Типи EC2-інстансів для робочих нод"
  type        = list(string)
}

variable "desired_size" {
  description = "Бажана кількість нод"
  type        = number
}

variable "min_size" {
  description = "Мінімальна кількість нод"
  type        = number
}

variable "max_size" {
  description = "Максимальна кількість нод"
  type        = number

  validation {
    condition     = var.min_size <= var.desired_size && var.desired_size <= var.max_size
    error_message = "Має виконуватися min_size <= desired_size <= max_size."
  }
}

variable "cluster_autoscaler_chart_version" {
  description = "Версія Helm-чарта autoscaler/cluster-autoscaler (образ v1.37 відповідає Kubernetes 1.37)"
  type        = string
  default     = "9.61.0"
}
