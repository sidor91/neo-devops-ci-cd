provider "aws" {
  region = "eu-central-1"
}

provider "aws" {
  alias  = "vpc"
  region = "us-west-2"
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
  vpc_name           = "vpc"
}

module "ecr" {
  source = "./modules/ecr"

  providers = {
    aws = aws.vpc
  }

  ecr_name             = "lesson-7-ecr"
  scan_on_push         = true
  force_delete         = true
  access_principal_arn = var.ecr_access_principal_arn
}

module "eks" {
  source = "./modules/eks"

  providers = {
    aws = aws.vpc
  }

  cluster_name       = "lesson-7-eks"
  kubernetes_version = var.kubernetes_version
  subnet_ids         = concat(module.vpc.private_subnets, module.vpc.public_subnets)
  node_subnet_ids    = module.vpc.private_subnets

  instance_types = ["t3.small"]
  desired_size   = 2
  min_size       = 2
  max_size       = 3
}
