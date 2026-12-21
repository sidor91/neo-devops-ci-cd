output "namespace" {
  description = "Namespace моніторингу"
  value       = helm_release.kube_prometheus_stack.namespace
}

output "grafana_admin_username" {
  description = "Логін адміністратора Grafana"
  value       = "admin"
}

output "grafana_admin_password" {
  description = "Пароль адміністратора Grafana"
  value       = random_password.grafana_admin.result
  sensitive   = true
}

output "grafana_port_forward_command" {
  description = "Команда для доступу до Grafana на http://localhost:3000"
  value       = "kubectl port-forward svc/grafana 3000:80 -n ${helm_release.kube_prometheus_stack.namespace}"
}

output "prometheus_port_forward_command" {
  description = "Команда для доступу до Prometheus на http://localhost:9090"
  value       = "kubectl port-forward svc/kube-prometheus-stack-prometheus 9090:9090 -n ${helm_release.kube_prometheus_stack.namespace}"
}
