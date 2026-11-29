output "repository_url" {
  description = "URL репозиторію ECR для Docker-образів"
  value       = aws_ecr_repository.this.repository_url
}
