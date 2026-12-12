output "namespace" {
  description = "Namespace Argo CD"
  value       = helm_release.argo_cd.namespace
}

output "admin_password" {
  description = "Початковий пароль користувача admin в Argo CD"
  value       = try(data.kubernetes_secret_v1.initial_admin.data["password"], null)
  sensitive   = true
}

output "url_command" {
  description = "Команда, що виводить URL Argo CD (LoadBalancer)"
  value       = "echo \"http://$(kubectl get svc argo-cd-argocd-server -n ${helm_release.argo_cd.namespace} -o jsonpath='{.status.loadBalancer.ingress[0].hostname}')\""
}

output "application_name" {
  description = "Назва Argo CD Application"
  value       = var.app_name
}
