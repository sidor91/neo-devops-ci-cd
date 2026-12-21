terraform {
  required_providers {
    aws = {
      source = "hashicorp/aws"
    }
    kubernetes = {
      source  = "hashicorp/kubernetes"
      version = "~> 3.6"
    }
    helm = {
      source  = "hashicorp/helm"
      version = "~> 3.3"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.9"
    }
  }
}

provider "aws" {
  region = "eu-central-1"
}

provider "aws" {
  alias  = "vpc"
  region = "us-west-2"
}

# Провайдери Kubernetes і Helm підключаються до кластера EKS.
# Токен щоразу видає AWS CLI, тому довгий apply не впирається в 15-хвилинний строк дії токена.
provider "kubernetes" {
  host                   = module.eks.cluster_endpoint
  cluster_ca_certificate = base64decode(module.eks.cluster_ca_certificate)

  exec {
    api_version = "client.authentication.k8s.io/v1beta1"
    command     = "aws"
    args        = ["eks", "get-token", "--region", "us-west-2", "--cluster-name", module.eks.cluster_name]
  }
}

provider "helm" {
  kubernetes = {
    host                   = module.eks.cluster_endpoint
    cluster_ca_certificate = base64decode(module.eks.cluster_ca_certificate)

    exec = {
      api_version = "client.authentication.k8s.io/v1beta1"
      command     = "aws"
      args        = ["eks", "get-token", "--region", "us-west-2", "--cluster-name", module.eks.cluster_name]
    }
  }
}

locals {
  vpc_cidr_block = "10.0.0.0/16"
}

# Бакет і таблиця вже існують (їх створено в попередніх уроках) і зберігають цей стейт.
# import-блоки (import.tf) додають їх у стейт проєкту без повторного створення.
module "s3_backend" {
  source      = "./modules/s3-backend"                # Шлях до модуля
  bucket_name = "neo-devops-tfstate-e7d16225c574d2f8" # Ім'я S3-бакета
  table_name  = "terraform-locks"                     # Ім'я DynamoDB
}

module "vpc" {
  source = "./modules/vpc"

  providers = {
    aws = aws.vpc
  }

  vpc_cidr_block     = local.vpc_cidr_block
  public_subnets     = ["10.0.1.0/24", "10.0.2.0/24", "10.0.3.0/24"]
  private_subnets    = ["10.0.4.0/24", "10.0.5.0/24", "10.0.6.0/24"]
  availability_zones = ["us-west-2a", "us-west-2b", "us-west-2c"]
  vpc_name           = "final-project"
}

module "ecr" {
  source = "./modules/ecr"

  providers = {
    aws = aws.vpc
  }

  ecr_name             = "final-project-ecr"
  scan_on_push         = true
  force_delete         = true
  access_principal_arn = var.ecr_access_principal_arn
}

module "eks" {
  source = "./modules/eks"

  providers = {
    aws        = aws.vpc
    kubernetes = kubernetes
    helm       = helm
  }

  cluster_name       = "final-project-eks"
  kubernetes_version = var.kubernetes_version
  subnet_ids         = concat(module.vpc.private_subnets, module.vpc.public_subnets)
  node_subnet_ids    = module.vpc.private_subnets

  # c7i-flex.large: 2 vCPU, 4 GiB, до 29 подів; доступний і в акаунтах AWS Free Tier, де t3.medium заборонено.
  # Jenkins, Argo CD, Prometheus, Grafana і Django потребують трьох нод;
  # Cluster Autoscaler додає четверту, коли поди не вміщуються (наприклад, під час збірки в Jenkins)
  instance_types = var.eks_instance_types
  desired_size   = var.eks_desired_size
  min_size       = var.eks_min_size
  max_size       = var.eks_max_size
}

module "jenkins" {
  source = "./modules/jenkins"

  providers = {
    aws        = aws.vpc
    kubernetes = kubernetes
    helm       = helm
    random     = random
  }

  cluster_name       = module.eks.cluster_name
  namespace          = "jenkins"
  storage_class      = module.eks.storage_class_name
  ecr_repository_arn = module.ecr.repository_arn
  ecr_repository_url = module.ecr.repository_url

  github_username    = var.github_username
  github_token       = var.github_token
  source_repo_url    = var.source_repo_url
  source_branch      = var.source_branch
  jenkinsfile_path   = "final-project/Django/Jenkinsfile"
  gitops_repo_url    = var.gitops_repo_url
  gitops_branch      = "main"
  gitops_values_file = "charts/django-app/values.yaml"

  depends_on = [module.eks]
}

module "argo_cd" {
  source = "./modules/argo_cd"

  providers = {
    kubernetes = kubernetes
    helm       = helm
    random     = random
  }

  namespace = "argocd"

  app_name            = "django-app"
  app_namespace       = "django-app"
  app_repo_url        = var.gitops_repo_url
  app_target_revision = "main"
  app_path            = "charts/django-app"
  image_repository    = module.ecr.repository_url

  # Підключення застосунку до Amazon RDS
  db_host     = module.rds.endpoint
  db_port     = module.rds.port
  db_name     = module.rds.db_name
  db_username = module.rds.username
  db_password = module.rds.password

  depends_on = [module.eks]
}

# База даних для застосунку: звичайний RDS або Aurora залежно від var.use_aurora.
# Розміщується в приватних підмережах; порт відкрито лише для security group кластера EKS,
# яку EKS вішає на керовані ноди, тобто базу бачать тільки поди кластера.
module "rds" {
  source = "./modules/rds"

  providers = {
    aws    = aws.vpc
    random = random
  }

  name           = "final-project-db"
  use_aurora     = var.use_aurora
  engine         = var.db_engine
  engine_version = var.db_engine_version
  instance_class = var.db_instance_class
  multi_az       = var.db_multi_az

  db_name  = "django"
  username = "django"

  vpc_id                     = module.vpc.vpc_id
  subnet_ids                 = module.vpc.private_subnets
  allowed_security_group_ids = [module.eks.cluster_security_group_id]

  parameters = {
    max_connections = "150"
  }

  tags = {
    Project = "final-project"
  }
}

# Prometheus і Grafana (kube-prometheus-stack) у namespace monitoring
module "monitoring" {
  source = "./modules/monitoring"

  providers = {
    kubernetes = kubernetes
    helm       = helm
    random     = random
  }

  namespace     = "monitoring"
  storage_class = module.eks.storage_class_name
  cluster_name  = module.eks.cluster_name
  region        = "us-west-2"

  depends_on = [module.eks]
}
