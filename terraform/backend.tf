terraform {
  backend "s3" {
    bucket       = "neo-devops-tfstate-e7d16225c574d2f8" # Назва S3-бакета
    key          = "lesson-4/terraform.tfstate"          # Шлях до файлу стейту
    region       = "eu-central-1"                        # Регіон AWS
    use_lockfile = true                                  # Блокування стейту через S3
    encrypt      = true                                  # Шифрування файлу стейту
  }
}
