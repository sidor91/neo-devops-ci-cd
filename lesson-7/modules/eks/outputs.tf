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
