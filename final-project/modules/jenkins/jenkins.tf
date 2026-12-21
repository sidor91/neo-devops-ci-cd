resource "kubernetes_namespace_v1" "jenkins" {
  metadata {
    name = var.namespace
  }
}

# Пароль адміністратора Jenkins
resource "random_password" "admin" {
  length  = 24
  special = false
}

# Токен GitHub для push у GitOps-репозиторій. JCasC читає його як ${github-credentials-token}
resource "kubernetes_secret_v1" "github" {
  metadata {
    name      = "github-credentials"
    namespace = kubernetes_namespace_v1.jenkins.metadata[0].name
  }

  data = {
    username = var.github_username
    token    = var.github_token
  }
}

# IAM-роль для подів-агентів: Kaniko пушить образи в ECR через EKS Pod Identity
resource "aws_iam_role" "agent" {
  name = "${var.cluster_name}-jenkins-agent"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Service = "pods.eks.amazonaws.com" }
      Action    = ["sts:AssumeRole", "sts:TagSession"]
    }]
  })
}

resource "aws_iam_role_policy" "agent_ecr_push" {
  name = "ecr-push"
  role = aws_iam_role.agent.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect   = "Allow"
        Action   = "ecr:GetAuthorizationToken"
        Resource = "*"
      },
      {
        Effect = "Allow"
        Action = [
          "ecr:BatchCheckLayerAvailability",
          "ecr:BatchGetImage",
          "ecr:CompleteLayerUpload",
          "ecr:DescribeImages",
          "ecr:GetDownloadUrlForLayer",
          "ecr:InitiateLayerUpload",
          "ecr:PutImage",
          "ecr:UploadLayerPart",
        ]
        Resource = var.ecr_repository_arn
      },
    ]
  })
}

resource "aws_eks_pod_identity_association" "agent" {
  cluster_name    = var.cluster_name
  namespace       = kubernetes_namespace_v1.jenkins.metadata[0].name
  service_account = var.agent_service_account
  role_arn        = aws_iam_role.agent.arn
}

resource "helm_release" "jenkins" {
  name       = "jenkins"
  repository = "https://charts.jenkins.io"
  chart      = "jenkins"
  version    = var.chart_version
  namespace  = kubernetes_namespace_v1.jenkins.metadata[0].name

  values = [templatefile("${path.module}/values.yaml", {
    storage_class         = var.storage_class
    agent_service_account = var.agent_service_account
    ecr_repository_url    = var.ecr_repository_url
    source_repo_url       = var.source_repo_url
    source_branch         = var.source_branch
    jenkinsfile_path      = var.jenkinsfile_path
    gitops_repo_url       = var.gitops_repo_url
    gitops_branch         = var.gitops_branch
    gitops_values_file    = var.gitops_values_file
  })]

  set_sensitive = [{
    name  = "controller.admin.password"
    value = random_password.admin.result
  }]

  # Перший старт завантажує плагіни, тому дає Jenkins більше часу
  timeout = 900
  wait    = true

  depends_on = [
    kubernetes_secret_v1.github,
    aws_eks_pod_identity_association.agent,
  ]
}
