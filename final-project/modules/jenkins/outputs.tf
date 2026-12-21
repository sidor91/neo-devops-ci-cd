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

output "port_forward_command" {
  description = "Команда для доступу до Jenkins на http://localhost:8080"
  value       = "kubectl port-forward svc/jenkins 8080:8080 -n ${helm_release.jenkins.namespace}"
}

output "agent_role_arn" {
  description = "IAM-роль агентів Jenkins для push в ECR"
  value       = aws_iam_role.agent.arn
}
