variable "namespace" {
  description = "Namespace для Prometheus і Grafana"
  type        = string
  default     = "monitoring"
}

variable "chart_version" {
  description = "Версія Helm-чарта prometheus-community/kube-prometheus-stack"
  type        = string
  default     = "96.9.1"
}

variable "storage_class" {
  description = "StorageClass для томів Prometheus і Grafana"
  type        = string
}

variable "prometheus_retention" {
  description = "Скільки часу Prometheus зберігає метрики"
  type        = string
  default     = "3d"
}

variable "prometheus_storage_size" {
  description = "Розмір тому Prometheus"
  type        = string
  default     = "10Gi"
}

variable "cluster_name" {
  description = "Назва кластера EKS (потрібна для очищення ресурсів Prometheus під час destroy)"
  type        = string
}

variable "region" {
  description = "Регіон кластера EKS"
  type        = string
}
