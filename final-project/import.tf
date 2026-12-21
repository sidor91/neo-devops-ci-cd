# S3-бакет і DynamoDB-таблиця для стейтів створені раніше й уже містять цей стейт.
# Після першого apply import-блоки нічого не роблять, тому їх можна не видаляти.
import {
  to = module.s3_backend.aws_s3_bucket.terraform_state
  id = "neo-devops-tfstate-e7d16225c574d2f8"
}

import {
  to = module.s3_backend.aws_s3_bucket_versioning.terraform_state_versioning
  id = "neo-devops-tfstate-e7d16225c574d2f8"
}

import {
  to = module.s3_backend.aws_s3_bucket_ownership_controls.terraform_state_ownership
  id = "neo-devops-tfstate-e7d16225c574d2f8"
}

import {
  to = module.s3_backend.aws_dynamodb_table.terraform_locks
  id = "terraform-locks"
}
