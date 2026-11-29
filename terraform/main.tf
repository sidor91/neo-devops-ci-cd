# Підключаємо модуль для S3 та DynamoDB
module "s3_backend" {
  source      = "./modules/s3-backend"                # Шлях до модуля
  bucket_name = "neo-devops-tfstate-e7d16225c574d2f8" # Ім'я S3-бакета
  table_name  = "terraform-locks"                     # Ім'я DynamoDB
}
