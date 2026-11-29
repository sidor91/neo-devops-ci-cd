# Домашнє завдання 4 · Docker

Django працює за Nginx і використовує PostgreSQL. Compose запускає PostgreSQL, чекає на готовність бази, застосовує міграції Django й запускає Nginx, коли застосунок відповідає на HTTP-запити.

## Запуск

Потрібні запущений Docker, Docker Compose та вільний локальний порт 80. Запустіть сервіси з кореня репозиторію.

```sh
cp .env.example .env
docker compose config --quiet
docker compose up -d --build
```

Відкрийте [http://localhost](http://localhost). На сторінці з’явиться `Django is running.`. Команда `docker-compose up -d --build` також працює, якщо Compose доступний під цим іменем.

## Перевірка

```sh
docker compose ps
curl -fsS http://localhost/
docker compose exec web python manage.py migrate --check
docker compose exec web python manage.py shell -c '
from django.db import connection

with connection.cursor() as cursor:
    cursor.execute("SELECT current_database()")
    print(cursor.fetchone()[0])
'
```

Очікувана назва бази з `.env.example` — `lesson4`. Щоб зупинити сервіси, виконайте `docker compose down`. Наступний `docker compose up -d` використає дані з іменованого тому `postgres_data`.

## Тема 5 · VPC у Terraform

Модуль [`terraform/modules/vpc`](terraform/modules/vpc) описує VPC `10.0.0.0/16` з трьома публічними та трьома приватними підмережами у `us-west-2`. Публічні підмережі мають маршрут через Internet Gateway. Приватні підмережі використовують спільний NAT Gateway з Elastic IP у першій публічній підмережі.

Щоб перевірити конфігурацію без доступу до AWS, виконайте з кореня репозиторію:

```sh
terraform -chdir=terraform init -backend=false
terraform -chdir=terraform fmt -check -recursive
terraform -chdir=terraform validate
```

Для `terraform plan` потрібні налаштовані облікові дані AWS та наявний S3-бакет у `eu-central-1`, указаний у [`backend.tf`](terraform/backend.tf). Спочатку виконайте `terraform -chdir=terraform init`.
