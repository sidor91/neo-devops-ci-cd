# Домашнє завдання 5 · IaC (Terraform)

Terraform зберігає стан у версіонованому S3-бакеті в `eu-central-1` під ключем `lesson-5/terraform.tfstate`. Таблиця DynamoDB `terraform-locks` блокує паралельні зміни стану. VPC та ECR розміщені в `us-west-2`.

## Структура

| Файл або каталог | Призначення |
| --- | --- |
| `main.tf` | Підключає провайдери й три модулі. |
| `backend.tf` | Налаштовує S3, шифрування та блокування через DynamoDB. |
| `variables.tf` і `outputs.tf` | Приймають ARN для доступу до ECR і виводять URL та ідентифікатори ресурсів. |
| `modules/s3-backend` | Створює S3-бакет із версіонуванням і таблицю DynamoDB з ключем `LockID`. |
| `modules/vpc` | Створює VPC `10.0.0.0/16` із трьома публічними та трьома приватними підмережами. Публічні підмережі використовують Internet Gateway, приватні — спільний NAT Gateway з Elastic IP. |
| `modules/ecr` | Створює приватний репозиторій `lesson-5-ecr` зі скануванням під час завантаження образів. Політика дозволяє push і pull указаній ролі або користувачу IAM. |

## Запуск із наявним бекендом

Потрібні Terraform з підтримкою блокування S3 через DynamoDB (перевірено на 1.17.2) і налаштовані облікові дані AWS. Для роботи з Docker також потрібен дозвіл IAM `ecr:GetAuthorizationToken`. Укажіть ARN конкретної ролі або користувача IAM у своєму акаунті.

```sh
cd lesson-5
export TF_VAR_ecr_access_principal_arn="arn:aws:iam::<ACCOUNT_ID>:role/<ROLE_NAME>"
terraform init
terraform fmt -check -recursive
terraform validate
terraform plan -out=lesson-5.tfplan
terraform apply lesson-5.tfplan
terraform output
```

Перевірте URL ECR, ID VPC і по три ID публічних та приватних підмереж. Повторний `terraform plan` має показати відсутність змін. Після перенесення стану з попередньої конфігурації використовуйте лише новий ключ S3 для керування цими ресурсами.

## Перший запуск у новому акаунті

Укажіть глобально унікальну назву бакета однаково в `main.tf` та `backend.tf`. Підготуйте змінну середовища з ARN, як у попередньому розділі. З каталогу `lesson-5` спочатку створіть S3 і DynamoDB із локальним станом у тимчасовому каталозі, потім перенесіть цей стан у S3. Під час `init -migrate-state` перевірте джерело та призначення перед підтвердженням.

```sh
umask 077
bootstrap_dir=$(mktemp -d)
cp -R main.tf variables.tf outputs.tf .terraform.lock.hcl modules "$bootstrap_dir/"
terraform -chdir="$bootstrap_dir" init
terraform -chdir="$bootstrap_dir" apply -target=module.s3_backend
cp backend.tf "$bootstrap_dir/"
terraform -chdir="$bootstrap_dir" init -migrate-state
terraform init
```

Перевірте S3-бакет і таблицю через `terraform state list`, після чого виконайте `plan` та `apply` з попереднього розділу. Локальна копія стану в тимчасовому каталозі може містити чутливі дані.

## Видалення ресурсів

Якщо тестові образи завантажували в ECR, спочатку видаліть їх. Для видалення навчальної мережі та ECR зі збереженням бекенду перевірте план і підтвердьте видалення потрібних ресурсів.

```sh
terraform plan -destroy -target=module.vpc -target=module.ecr
terraform destroy -target=module.vpc -target=module.ecr
```

Повний `terraform destroy` охоплює також бакет і таблицю. Якщо вони виділені лише для цієї роботи й підлягають видаленню, спочатку збережіть резервну копію та перенесіть стан у тимчасовий локальний бекенд. Для видалення версіонованого бакета потрібно прибрати його об'єкти та їхні версії.
