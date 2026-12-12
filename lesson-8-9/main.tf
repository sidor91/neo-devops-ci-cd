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

  vpc_cidr_block     = "10.0.0.0/16"
  public_subnets     = ["10.0.1.0/24", "10.0.2.0/24", "10.0.3.0/24"]
  private_subnets    = ["10.0.4.0/24", "10.0.5.0/24", "10.0.6.0/24"]
  availability_zones = ["us-west-2a", "us-west-2b", "us-west-2c"]
  vpc_name           = "lesson-8-9"
}

module "ecr" {
  source = "./modules/ecr"

  providers = {
    aws = aws.vpc
  }

  ecr_name             = "lesson-8-9-ecr"
  scan_on_push         = true
  force_delete         = true
  access_principal_arn = var.ecr_access_principal_arn
}

module "eks" {
  source = "./modules/eks"

  providers = {
    aws        = aws.vpc
    kubernetes = kubernetes
  }

  cluster_name       = "lesson-8-9-eks"
  kubernetes_version = var.kubernetes_version
  subnet_ids         = concat(module.vpc.private_subnets, module.vpc.public_subnets)
  node_subnet_ids    = module.vpc.private_subnets

  # Jenkins, Argo CD і Django разом не вміщуються на t3.small (ліміт 11 подів на ноду).
  # c7i-flex.large: 2 vCPU, 4 GiB, до 29 подів; доступний і в акаунтах AWS Free Tier, де t3.medium заборонено
  instance_types = ["c7i-flex.large"]
  desired_size   = 2
  min_size       = 2
  max_size       = 3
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
  jenkinsfile_path   = "lesson-8-9/Jenkinsfile"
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

  depends_on = [module.eks]
}
