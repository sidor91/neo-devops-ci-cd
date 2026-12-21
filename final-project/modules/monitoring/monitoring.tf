resource "kubernetes_namespace_v1" "monitoring" {
  metadata {
    name = var.namespace
  }
}

# Пароль admin у Grafana
resource "random_password" "grafana_admin" {
  length  = 24
  special = false
}

resource "kubernetes_secret_v1" "grafana_admin" {
  metadata {
    name      = "grafana-admin"
    namespace = kubernetes_namespace_v1.monitoring.metadata[0].name
  }

  data = {
    admin-user     = "admin"
    admin-password = random_password.grafana_admin.result
  }
}

# Prometheus Operator, Prometheus, Grafana, node-exporter і kube-state-metrics одним чартом.
# Чарт також додає правила алертів і готові дашборди Kubernetes у Grafana.
resource "helm_release" "kube_prometheus_stack" {
  name       = "kube-prometheus-stack"
  repository = "https://prometheus-community.github.io/helm-charts"
  chart      = "kube-prometheus-stack"
  version    = var.chart_version
  namespace  = kubernetes_namespace_v1.monitoring.metadata[0].name

  values = [templatefile("${path.module}/values.yaml", {
    storage_class           = var.storage_class
    retention               = var.prometheus_retention
    prometheus_storage_size = var.prometheus_storage_size
    grafana_admin_secret    = kubernetes_secret_v1.grafana_admin.metadata[0].name
  })]

  timeout = 900
  wait    = true
}
