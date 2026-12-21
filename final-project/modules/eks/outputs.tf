output "cluster_name" {
  description = "Назва кластера EKS"
  value       = aws_eks_cluster.this.name
}

output "cluster_endpoint" {
  description = "API endpoint кластера EKS"
  value       = aws_eks_cluster.this.endpoint
}

output "cluster_version" {
  description = "Версія Kubernetes у кластері"
  value       = aws_eks_cluster.this.version
}

output "node_group_name" {
  description = "Назва групи робочих нод"
  value       = aws_eks_node_group.this.node_group_name
}

output "kubeconfig_command" {
  description = "Команда для налаштування доступу kubectl"
  value       = "aws eks update-kubeconfig --region ${data.aws_region.current.region} --name ${aws_eks_cluster.this.name}"
}

output "cluster_ca_certificate" {
  description = "CA-сертифікат кластера в base64"
  value       = aws_eks_cluster.this.certificate_authority[0].data
}

output "storage_class_name" {
  description = "StorageClass за замовчуванням на основі EBS gp3"
  value       = kubernetes_storage_class_v1.gp3.metadata[0].name
}

output "cluster_security_group_id" {
  description = "Security group кластера, яку EKS вішає на control plane і керовані ноди"
  value       = aws_eks_cluster.this.vpc_config[0].cluster_security_group_id
}

output "cluster_autoscaler_role_arn" {
  description = "IAM-роль Cluster Autoscaler (EKS Pod Identity)"
  value       = aws_iam_role.cluster_autoscaler.arn
}
