# Домашнє завдання 10 · Універсальний Terraform-модуль для баз даних

До інфраструктури [уроку 8–9](../lesson-8-9/) (VPC, ECR, EKS, Jenkins, Argo CD) додано модуль [`modules/rds`](modules/rds/). Він створює базу PostgreSQL або MySQL, і тип бази задає один прапор:

- `use_aurora = false` — один інстанс RDS (`aws_db_instance`);
- `use_aurora = true` — Aurora Cluster з інстансом-writer (`aws_rds_cluster` + `aws_rds_cluster_instance`).

В обох режимах модуль сам створює DB Subnet Group, Security Group і Parameter Group з параметрами `max_connections`, `log_statement`, `work_mem`. Engine, версія, клас інстансу й Multi-AZ задаються змінними.

**Повний опис модуля — змінні, виводи, приклади й те, як змінити тип бази, — у [modules/rds/README.md](modules/rds/README.md).**

## Приклад використання

Так модуль підключено в [`main.tf`](main.tf): база в приватних підмережах VPC, доступна лише зсередини VPC, зокрема з подів EKS.

```hcl
module "rds" {
  source = "./modules/rds"

  providers = {
    aws    = aws.vpc
    random = random
  }

  name           = "lesson-10-db"
  use_aurora     = var.use_aurora        # false — RDS, true — Aurora
  engine         = var.db_engine         # postgres | mysql
  engine_version = var.db_engine_version # null — 17 для postgres, 8.0 для mysql
  instance_class = var.db_instance_class # null — db.t3.micro (RDS) / db.t4g.medium (Aurora)
  multi_az       = var.db_multi_az

  db_name  = "django"
  username = "django"

  vpc_id              = module.vpc.vpc_id
  subnet_ids          = module.vpc.private_subnets
  allowed_cidr_blocks = [local.vpc_cidr_block]

  parameters = {
    max_connections = "150"
  }

  tags = {
    Project = "lesson-10"
  }
}
```

Режим перемикається без редагування коду, через змінні кореня:

```sh
terraform apply                                          # PostgreSQL 17 на RDS db.t3.micro
terraform apply -var use_aurora=true                     # Aurora PostgreSQL 17, writer db.t4g.medium
terraform apply -var db_engine=mysql                     # MySQL 8.0 на RDS
terraform apply -var use_aurora=true -var db_multi_az=true                    # Aurora + reader
terraform apply -var use_aurora=true -var db_instance_class=db.serverless     # Aurora Serverless v2
```

## Структура

```text
lesson-10/
├── main.tf                 # Провайдери (AWS, Kubernetes, Helm) і модулі, зокрема module "rds"
├── backend.tf              # Бекенд S3 + DynamoDB, ключ lesson-10/terraform.tfstate
├── variables.tf            # Змінні інфраструктури та бази (use_aurora, db_engine, db_instance_class…)
├── outputs.tf              # Виводи, зокрема db_endpoint, db_port, db_password
├── Jenkinsfile             # Pipeline з уроку 8–9
├── modules/
│   ├── s3-backend/         # S3-бакет і DynamoDB
│   ├── vpc/                # VPC, підмережі, IGW, NAT, маршрути
│   ├── ecr/                # Репозиторій ECR
│   ├── eks/                # Кластер EKS і драйвер EBS CSI
│   ├── rds/                # ✅ Новий модуль бази даних
│   │   ├── rds.tf          # aws_db_instance (use_aurora = false)
│   │   ├── aurora.tf       # aws_rds_cluster, writer, readers, cluster parameter group (use_aurora = true)
│   │   ├── shared.tf       # DB Subnet Group, Security Group, DB Parameter Group, пароль, версія
│   │   ├── variables.tf    # Змінні з типами, описами й значеннями за замовчуванням
│   │   ├── outputs.tf      # Endpoint, порт, облікові дані, ID ресурсів
│   │   ├── README.md       # Документація модуля
│   │   └── tests/          # terraform test з mock-провайдером
│   ├── jenkins/            # Helm-реліз Jenkins
│   └── argo_cd/            # Helm-реліз Argo CD і чарт з Application
└── charts/
    └── django-app/         # Helm-чарт застосунку
```

Від уроку 8–9 змінилися лише імена (`lesson-10`, `lesson-10-ecr`, `lesson-10-eks`), ключ стейту і гілка, яку збирає Jenkins (`lesson-db-module`). Як працює CI/CD з Jenkins і Argo CD, описано в [README уроку 8–9](../lesson-8-9/README.md).

## Вимоги

- Terraform ≥ 1.10 (перевірено на 1.17.2), AWS CLI v2.
- Облікові дані AWS з правами на S3 і DynamoDB (стейт), EC2/VPC і RDS. Для повного стека також потрібні права на IAM, ECR та EKS.
- Бакет `neo-devops-tfstate-e7d16225c574d2f8` і таблиця `terraform-locks` уже створені на попередніх уроках. Якщо їх немає, створіть їх, як описано в [README уроку 7](../lesson-7/README.md#перший-запуск-бекенд-стейтів).

## Перевірка модуля без AWS

```sh
cd lesson-10/modules/rds
terraform init
terraform test
```

`terraform test` з mock-провайдером перевіряє 6 сценаріїв: RDS за замовчуванням, Aurora, Aurora з reader, Serverless v2, MySQL з перевизначеним параметром і заборону `db.serverless` без Aurora.

## Запуск лише бази (VPC + RDS)

Щоб перевірити модуль, не потрібно піднімати EKS, Jenkins і Argo CD: досить VPC і бази.

```sh
cd lesson-10
export TF_VAR_ecr_access_principal_arn="$(aws sts get-caller-identity --query Arn --output text)"
export TF_VAR_github_token="unused"   # потрібен лише модулю jenkins, який тут не створюється

terraform init
terraform fmt -check -recursive
terraform validate

# 1. Звичайний RDS
terraform apply -target=module.vpc -target=module.rds
terraform output db_type db_engine db_endpoint db_parameter_group_name

# 2. Той самий модуль в режимі Aurora: інстанс RDS видаляється, створюються кластер і writer
terraform apply -target=module.vpc -target=module.rds -var use_aurora=true
terraform output db_type db_engine db_endpoint db_reader_endpoint db_cluster_parameter_group_name
```

RDS створюється приблизно за 5–7 хвилин, Aurora — за 10–15 хвилин. Перевірка параметрів:

```sh
aws rds describe-db-parameters --region us-west-2 \
  --db-parameter-group-name "$(terraform output -raw db_parameter_group_name)" --source user \
  --query 'Parameters[].[ParameterName,ParameterValue,ApplyMethod]' --output table
```

База доступна лише з VPC. Підключитися до неї можна з пода в кластері EKS:

```sh
kubectl run psql --rm -it --image=postgres:17 --restart=Never -- \
  psql "host=$(terraform output -raw db_endpoint) dbname=django user=django password=$(terraform output -raw db_password) sslmode=require"
```

## Повний стек

Повний запуск з EKS, Jenkins і Argo CD такий самий, як в [уроці 8–9](../lesson-8-9/README.md#1-застосування-terraform): `terraform plan` і `terraform apply` без `-target`. Справжній токен GitHub передається в `TF_VAR_github_token`.

## Результати перевірки

_Буде заповнено після перевірки в AWS._

## Видалення ресурсів

```sh
terraform destroy -target=module.rds -target=module.vpc
```

Якщо запускався повний стек, спочатку видаліть Argo CD і Jenkins, як описано в [уроці 8–9](../lesson-8-9/README.md#4-видалення-ресурсів). Бакет і таблиця стейтів лишаються, бо їх використовують інші уроки.
