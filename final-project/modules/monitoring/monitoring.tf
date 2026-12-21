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

# prometheus-operator ставить на ресурс Prometheus фіналізатор monitoring.coreos.com/status-cleanup
# і знімає його лише сам. helm uninstall видаляє оператора одночасно з цим ресурсом, тож фіналізатор
# лишається, а namespace monitoring назавжди зависає в Terminating.
# Цей ресурс залежить від релізу, тому під час destroy видаляється першим: поки оператор ще працює,
# видаляє ресурси Prometheus і чекає, доки оператор зніме фіналізатор.
resource "terraform_data" "prometheus_cleanup" {
  input = {
    cluster_name = var.cluster_name
    region       = var.region
    namespace    = helm_release.kube_prometheus_stack.namespace
  }

  provisioner "local-exec" {
    when        = destroy
    interpreter = ["/bin/sh", "-c"]
    command     = <<-EOT
      set -eu
      KUBECONFIG="$(mktemp)"
      export KUBECONFIG
      trap 'rm -f "$KUBECONFIG"' EXIT
      aws eks update-kubeconfig --region "${self.input.region}" --name "${self.input.cluster_name}" >/dev/null
      kubectl delete prometheuses.monitoring.coreos.com --all -n "${self.input.namespace}" --wait=true --timeout=5m --ignore-not-found
    EOT
  }
}
