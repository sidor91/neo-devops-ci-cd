terraform {
  backend "s3" {
    bucket         = "neo-devops-tfstate-e7d16225c574d2f8"
    key            = "lesson-8-9/terraform.tfstate"
    region         = "eu-central-1"
    dynamodb_table = "terraform-locks"
    encrypt        = true
  }
}
