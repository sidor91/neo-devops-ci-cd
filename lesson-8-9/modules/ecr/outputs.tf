output "repository_url" {
  description = "URL репозиторію ECR для Docker-образів"
  value       = aws_ecr_repository.this.repository_url
}

output "repository_name" {
  description = "Назва репозиторію ECR"
  value       = aws_ecr_repository.this.name
}

output "repository_arn" {
  description = "ARN репозиторію ECR"
  value       = aws_ecr_repository.this.arn
}
