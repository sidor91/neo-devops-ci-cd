output "namespace" {
  description = "Namespace Argo CD"
  value       = helm_release.argo_cd.namespace
}

output "admin_password" {
  description = "Початковий пароль користувача admin в Argo CD"
  value       = try(data.kubernetes_secret_v1.initial_admin.data["password"], null)
  sensitive   = true
}

output "port_forward_command" {
  description = "Команда для доступу до Argo CD на https://localhost:8081"
  value       = "kubectl port-forward svc/argocd-server 8081:443 -n ${helm_release.argo_cd.namespace}"
}

output "application_name" {
  description = "Назва Argo CD Application"
  value       = var.app_name
}
