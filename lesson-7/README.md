# Домашнє завдання 7 · Kubernetes (EKS) і Helm

Terraform створює кластер EKS у VPC з уроку 5 і репозиторій ECR. Docker-образ Django з уроку 4 завантажується в ECR, а Helm-чарт `charts/django-app` розгортає його в кластері разом із PostgreSQL. Застосунок доступний ззовні через Service типу `LoadBalancer`, а HPA масштабує його від 2 до 6 подів, коли навантаження на CPU перевищує 70%.

## Архітектура

| Компонент | Де | Опис |
| --- | --- | --- |
| Стан Terraform | S3 + DynamoDB, `eu-central-1` | Ключ `lesson-7/terraform.tfstate`, блокування в таблиці `terraform-locks`. |
| VPC | `us-west-2` | `10.0.0.0/16`, три публічні й три приватні підмережі, NAT Gateway. Підмережі мають теги `kubernetes.io/role/elb` і `kubernetes.io/role/internal-elb` для LoadBalancer. |
| ECR | `us-west-2` | Репозиторій `lesson-7-ecr` зі скануванням образів під час push. |
| EKS | `us-west-2` | Кластер `lesson-7-eks`, керована група з двох нод `t3.small` у приватних підмережах (максимум три). Аддони: `vpc-cni`, `kube-proxy`, `coredns`, `metrics-server`, `eks-pod-identity-agent` і `aws-ebs-csi-driver`. Контролер EBS CSI отримує права IAM через EKS Pod Identity з окремої ролі `lesson-7-eks-ebs-csi-role`, бо поди на нодах Amazon Linux 2023 не мають доступу до облікових даних ролі ноди через IMDS. |
| Helm-чарт | кластер | Deployment Django, Service LoadBalancer, HPA, ConfigMap, Secret і StatefulSet PostgreSQL з томом EBS. |

## Структура

```text
lesson-7/
├── main.tf                # Провайдери та модулі s3_backend, vpc, ecr, eks
├── backend.tf             # Бекенд S3 + DynamoDB
├── variables.tf           # ARN для доступу до ECR, версія Kubernetes
├── outputs.tf             # URL ECR, ID VPC і підмереж, дані кластера
├── docs/screenshots/      # Скриншоти перевірки
├── modules/
│   ├── s3-backend/        # S3-бакет зі стейтами та таблиця блокувань
│   ├── vpc/               # VPC, підмережі, Internet Gateway, NAT, маршрути
│   ├── ecr/               # Репозиторій ECR і його політика доступу
│   └── eks/               # IAM-ролі, кластер, група нод, аддони
└── charts/django-app/
    ├── Chart.yaml
    ├── values.yaml        # Образ, Service, змінні ConfigMap, ресурси, HPA, PostgreSQL
    └── templates/
        ├── deployment.yaml   # Django з ECR, envFrom з ConfigMap і Secret
        ├── service.yaml      # LoadBalancer, порт 80 → 8000
        ├── hpa.yaml          # 2–6 подів, CPU 70%
        ├── configmap.yaml    # Змінні середовища з уроку 4
        ├── secret.yaml       # DJANGO_SECRET_KEY і POSTGRES_PASSWORD
        └── postgresql.yaml   # StatefulSet, headless Service, StorageClass gp3
```

### Змінні середовища

Змінні з `lesson-4/.env.example` розділено так:

| Змінна | Ресурс | Значення за замовчуванням |
| --- | --- | --- |
| `POSTGRES_DB` | ConfigMap | `lesson4` |
| `POSTGRES_USER` | ConfigMap | `django` |
| `POSTGRES_HOST` | ConfigMap | Service PostgreSQL із чарту |
| `POSTGRES_PORT` | ConfigMap | `5432` |
| `DJANGO_ALLOWED_HOSTS` | ConfigMap | `*`, бо hostname LoadBalancer стає відомий лише після створення Service |
| `DJANGO_SECRET_KEY` | Secret | Генерується під час встановлення і зберігається між `helm upgrade` |
| `POSTGRES_PASSWORD` | Secret | Генерується під час встановлення і зберігається між `helm upgrade` |

Deployment підключає ConfigMap і Secret через `envFrom`. Паролі й ключі не потрапляють у ConfigMap. Їх можна задати явно через `--set secrets.postgresPassword=...` і `--set secrets.djangoSecretKey=...`. Щоб Django читав `DJANGO_ALLOWED_HOSTS` і `POSTGRES_PORT`, у `lesson-4/config/settings.py` додано їх підтримку. Без цих змінних налаштування уроку 4 залишаються такими самими, як раніше.

## Вимоги

- Terraform ≥ 1.10 (перевірено на 1.17.2), AWS CLI v2, kubectl, Helm (перевірено на 4.3), Docker із buildx.
- Облікові дані AWS з правами на S3, DynamoDB, EC2/VPC, IAM, ECR та EKS.
- ARN ролі або користувача IAM, який завантажуватиме образи в ECR, наприклад з `aws sts get-caller-identity`.

## 1. Інфраструктура

### Перший запуск: бекенд стейтів

Якщо S3-бакета й таблиці DynamoDB ще немає, спочатку створіть їх із локальним станом, а потім перенесіть цей стан у S3. Назва бакета має бути однаковою в `main.tf` і `backend.tf`.

```sh
cd lesson-7
export TF_VAR_ecr_access_principal_arn="$(aws sts get-caller-identity --query Arn --output text)"

umask 077
bootstrap_dir=$(mktemp -d)
cp -R main.tf variables.tf outputs.tf .terraform.lock.hcl modules "$bootstrap_dir/"
terraform -chdir="$bootstrap_dir" init
terraform -chdir="$bootstrap_dir" apply -target=module.s3_backend
cp backend.tf "$bootstrap_dir/"
terraform -chdir="$bootstrap_dir" init -migrate-state
terraform init
```

Якщо бекенд уже існує, достатньо `terraform init`.

### VPC, ECR і EKS

```sh
terraform fmt -check -recursive
terraform validate
terraform plan -out=lesson-7.tfplan
terraform apply lesson-7.tfplan
terraform output
```

Створення кластера й нод триває приблизно 15 хвилин. Повторний `terraform plan` має показати відсутність змін.

### Доступ kubectl

Той, хто створив кластер, автоматично отримує права адміністратора через EKS access entry.

```sh
$(terraform output -raw kubeconfig_command)
kubectl get nodes
kubectl get pods -n kube-system
```

Обидві ноди мають бути в стані `Ready`, а поди `coredns`, `eks-pod-identity-agent`, `ebs-csi-*` і `metrics-server` — у стані `Running`.

## 2. Docker-образ у ECR

Ноди працюють на `x86_64`, тому на Mac з Apple Silicon образ збирається з `--platform linux/amd64`.

```sh
ECR_URL=$(terraform output -raw ecr_repository_url)
aws ecr get-login-password --region us-west-2 \
  | docker login --username AWS --password-stdin "${ECR_URL%%/*}"
docker buildx build --platform linux/amd64 -t "$ECR_URL:1.0.0" --push ../lesson-4
aws ecr describe-images --region us-west-2 --repository-name lesson-7-ecr \
  --query 'imageDetails[].imageTags'
```

## 3. Розгортання через Helm

```sh
helm lint charts/django-app --set image.repository="$ECR_URL"
helm upgrade --install django-app charts/django-app \
  --set image.repository="$ECR_URL" \
  --set image.tag=1.0.0 \
  --wait --timeout 10m
```

Init-контейнер `wait-for-postgres` чекає, поки PostgreSQL почне приймати з'єднання, після чого Django застосовує міграції й запускається. Під час першого запуску один із подів Django може перезапуститися один раз, якщо обидва поди одночасно застосовують міграції до порожньої бази.

## 4. Перевірка

```sh
helm list
kubectl get deploy,sts,svc,hpa,cm,pvc,pods
kubectl exec deploy/django-app -- env | grep -E 'POSTGRES_(DB|USER|HOST|PORT)|DJANGO_ALLOWED_HOSTS'

LB_HOST=$(kubectl get svc django-app -o jsonpath='{.status.loadBalancer.ingress[0].hostname}')
curl -fsS "http://$LB_HOST/"
```

Очікуваний результат:

- два поди `django-app` і под `django-app-postgresql-0` у стані `Running`;
- у Service `django-app` є публічний hostname балансувальника. DNS-запис може з'явитися через 1–3 хвилини;
- `curl` повертає `Django is running.`;
- `kubectl get hpa` показує поточне навантаження CPU і межі `2`–`6`.

### Перевірка HPA під навантаженням

```sh
kubectl run load-generator --image=busybox:1.37 --restart=Never -- \
  sh -c 'while true; do wget -q -O- http://django-app/ >/dev/null; done'
kubectl get hpa django-app -w
```

Коли CPU перевищить 70%, кількість подів зросте понад 2, але не більше ніж до 6. Після зупинки навантаження HPA приблизно за 5 хвилин зменшить кількість подів до 2.

```sh
kubectl delete pod load-generator
```

## Результати перевірки

Перевірено 12.12.2026 у кластері `lesson-7-eks` (Kubernetes 1.37, дві ноди `t3.small`):

- `terraform plan` після `apply` — `No changes`;
- в ECR завантажено образ `lesson-7-ecr:1.0.0` (`linux/amd64`, ~57 МБ);
- `helm list` — реліз `django-app`, чарт `django-app-0.1.0`, статус `deployed`;
- два поди Django і под PostgreSQL у стані `Running`, PVC `data-django-app-postgresql-0` у стані `Bound` (gp3, 1 Gi);
- у контейнері Django є змінні `POSTGRES_DB`, `POSTGRES_USER`, `POSTGRES_HOST`, `POSTGRES_PORT` і `DJANGO_ALLOWED_HOSTS` з ConfigMap, `migrate --check` проходить;
- `curl http://<hostname ELB>/` повертає `Django is running.`;
- під навантаженням HPA збільшив кількість подів 2 → 4 → 6 (CPU до 419% від запиту при цілі 70%) і не перевищив максимум. Через ~5 хвилин після зупинки навантаження кількість подів повернулася до 2.

### Скриншоти

Скриншоти зроблено з реального виводу команд у розгорнутому кластері. Номер AWS-акаунта замінено на `<ACCOUNT_ID>`.

**Ресурси Terraform**

![terraform output](docs/screenshots/01-terraform.png)

**Ноди EKS і системні поди**

![Ноди та поди kube-system](docs/screenshots/02-cluster.png)

**Образ Django в ECR**

![Образ в ECR](docs/screenshots/03-ecr.png)

**Helm-реліз: Deployment, StatefulSet, Service, HPA, PVC і поди**

![helm list і ресурси кластера](docs/screenshots/04-helm.png)

**ConfigMap підключено до Django через envFrom**

![ConfigMap і змінні в поді](docs/screenshots/05-configmap.png)

**Доступ через LoadBalancer**

![curl до ELB](docs/screenshots/06-curl.png)

![Сторінка Django у браузері](docs/screenshots/08-browser.png)

**HPA масштабує поди 2 → 4 → 6 під навантаженням**

![HPA під навантаженням](docs/screenshots/07-hpa.png)

## 5. Видалення ресурсів

Спочатку видаліть реліз Helm. Це прибирає балансувальник і том EBS. Якщо цього не зробити, `terraform destroy` не зможе видалити VPC.

```sh
helm uninstall django-app
kubectl get svc,pvc
terraform plan -destroy -target=module.eks -target=module.ecr -target=module.vpc
terraform destroy -target=module.eks -target=module.ecr -target=module.vpc
```

ECR створено з `force_delete = true`, тому репозиторій видаляється разом з образами. Бакет і таблиця стейтів залишаються. Щоб видалити й їх, спочатку перенесіть стан у локальний бекенд, як описано в README уроку 5.
