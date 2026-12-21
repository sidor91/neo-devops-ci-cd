# Cluster Autoscaler додає ноди, коли поди не вміщуються (Pending), і прибирає недовантажені.
# EKS сам ставить на Auto Scaling Group керованої групи нод теги
# k8s.io/cluster-autoscaler/enabled і k8s.io/cluster-autoscaler/<cluster>, за якими працює auto-discovery.

locals {
  cluster_autoscaler_namespace       = "kube-system"
  cluster_autoscaler_service_account = "cluster-autoscaler"
}

resource "aws_iam_role" "cluster_autoscaler" {
  name = "${var.cluster_name}-cluster-autoscaler"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Service = "pods.eks.amazonaws.com" }
      Action    = ["sts:AssumeRole", "sts:TagSession"]
    }]
  })
}

# Мінімальні права з документації Cluster Autoscaler; змінювати можна лише ASG цього кластера
resource "aws_iam_role_policy" "cluster_autoscaler" {
  name = "cluster-autoscaler"
  role = aws_iam_role.cluster_autoscaler.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "autoscaling:DescribeAutoScalingGroups",
          "autoscaling:DescribeAutoScalingInstances",
          "autoscaling:DescribeLaunchConfigurations",
          "autoscaling:DescribeScalingActivities",
          "autoscaling:DescribeTags",
          "ec2:DescribeImages",
          "ec2:DescribeInstanceTypes",
          "ec2:DescribeLaunchTemplateVersions",
          "ec2:GetInstanceTypesFromInstanceRequirements",
          "eks:DescribeNodegroup",
        ]
        Resource = "*"
      },
      {
        Effect = "Allow"
        Action = [
          "autoscaling:SetDesiredCapacity",
          "autoscaling:TerminateInstanceInAutoScalingGroup",
        ]
        Resource = "*"
        Condition = {
          StringEquals = {
            "aws:ResourceTag/k8s.io/cluster-autoscaler/${var.cluster_name}" = "owned"
          }
        }
      },
    ]
  })
}

resource "aws_eks_pod_identity_association" "cluster_autoscaler" {
  cluster_name    = aws_eks_cluster.this.name
  namespace       = local.cluster_autoscaler_namespace
  service_account = local.cluster_autoscaler_service_account
  role_arn        = aws_iam_role.cluster_autoscaler.arn
}

resource "helm_release" "cluster_autoscaler" {
  name       = "cluster-autoscaler"
  repository = "https://kubernetes.github.io/autoscaler"
  chart      = "cluster-autoscaler"
  version    = var.cluster_autoscaler_chart_version
  namespace  = local.cluster_autoscaler_namespace

  values = [yamlencode({
    cloudProvider = "aws"
    awsRegion     = data.aws_region.current.region
    autoDiscovery = {
      clusterName = aws_eks_cluster.this.name
    }
    rbac = {
      serviceAccount = {
        create = true
        name   = local.cluster_autoscaler_service_account
      }
    }
    extraArgs = {
      # Ноду можна прибрати, якщо поди на ній займають менше половини її ресурсів
      "scale-down-utilization-threshold" = "0.5"
      "scale-down-unneeded-time"         = "5m"
      "skip-nodes-with-local-storage"    = "false"
      "balance-similar-node-groups"      = "true"
      "expander"                         = "least-waste"
    }
    resources = {
      requests = { cpu = "50m", memory = "128Mi" }
      limits   = { memory = "512Mi" }
    }
  })]

  depends_on = [
    aws_eks_addon.after_nodes,
    aws_eks_pod_identity_association.cluster_autoscaler,
  ]
}
