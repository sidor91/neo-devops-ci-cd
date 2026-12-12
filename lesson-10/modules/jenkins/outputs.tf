output "namespace" {
  description = "Namespace Jenkins"
  value       = helm_release.jenkins.namespace
}

output "admin_username" {
  description = "Логін адміністратора Jenkins"
  value       = "admin"
}

output "admin_password" {
  description = "Пароль адміністратора Jenkins"
  value       = random_password.admin.result
  sensitive   = true
}

output "url_command" {
  description = "Команда, що виводить URL Jenkins (LoadBalancer)"
  value       = "echo \"http://$(kubectl get svc jenkins -n ${helm_release.jenkins.namespace} -o jsonpath='{.status.loadBalancer.ingress[0].hostname}')\""
}

output "agent_role_arn" {
  description = "IAM-роль агентів Jenkins для push в ECR"
  value       = aws_iam_role.agent.arn
}
