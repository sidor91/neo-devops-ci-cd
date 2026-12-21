# Фінальний проєкт · DevOps CI/CD

Інфраструктура в AWS, повністю описана Terraform: мережа, кластер Kubernetes, база даних, реєстр образів, CI/CD і моніторинг. Застосунок — Django з [уроку 4](../lesson-4/), який працює в EKS і зберігає дані в Amazon RDS.

| Компонент | Що робить | Де описано |
|---|---|---|
| **VPC** | 3 публічні й 3 приватні підмережі в `us-west-2a/b/c`, Internet Gateway, NAT Gateway | [`modules/vpc`](modules/vpc/) |
| **EKS** | Кластер Kubernetes, ноди `c7i-flex.large` у приватних підмережах, EBS CSI, metrics-server, Cluster Autoscaler | [`modules/eks`](modules/eks/) |
| **RDS** | PostgreSQL 17 у приватних підмережах; прапор `use_aurora` перемикає на Aurora | [`modules/rds`](modules/rds/) |
| **ECR** | Репозиторій Docker-образів Django зі скануванням під час push | [`modules/ecr`](modules/ecr/) |
| **Jenkins** | Збирає образ через Kaniko, пушить в ECR, оновлює тег у GitOps-репозиторії | [`modules/jenkins`](modules/jenkins/), [`Django/Jenkinsfile`](Django/Jenkinsfile) |
| **Argo CD** | Стежить за GitOps-репозиторієм і синхронізує застосунок у кластері | [`modules/argo_cd`](modules/argo_cd/) |
| **Prometheus + Grafana** | Метрики кластера, нод, подів і HPA; готові дашборди | [`modules/monitoring`](modules/monitoring/) |
| **S3 + DynamoDB** | Віддалений стейт Terraform і блокування | [`modules/s3-backend`](modules/s3-backend/) |

## Архітектура

```text
                          GitHub
        neo-devops-ci-cd (код)      neo-devops-gitops (Helm-чарт)
               │  poll SCM                  ▲  push image.tag     │ watch
               ▼                            │                     ▼
┌──────────────────────────── EKS: final-project-eks ─────────────────────────────┐
│  jenkins ── агент Kaniko ── push ──► ECR final-project-ecr                       │
│                                                                                   │
│  argocd ── sync ──► django-app: Deployment + HPA (2–6 подів) + Service LB ◄── інтернет
│                                   │                                               │
│  monitoring: Prometheus ◄─ scrape ─ node-exporter, kube-state-metrics, kubelet    │
│              Grafana ──► Prometheus                                               │
│  kube-system: Cluster Autoscaler (2–4 ноди), metrics-server, EBS CSI              │
└───────────────────────────────────┼───────────────────────────────────────────────┘
                                    │ TCP 5432, лише з security group кластера
                                    ▼
                    RDS PostgreSQL final-project-db (приватні підмережі)
```

CI/CD-цикл:

1. Коміт у гілку `final-project` репозиторію [neo-devops-ci-cd](https://github.com/sidor91/neo-devops-ci-cd/tree/final-project).
2. Jenkins (job `django-app-ci`, poll SCM раз на 5 хвилин) запускає [`Django/Jenkinsfile`](Django/Jenkinsfile): Kaniko збирає образ з [`Django/`](Django/) і пушить його в ECR з тегом `<номер збірки>-<короткий SHA>`.
3. Jenkins записує цей тег у `charts/django-app/values.yaml` GitOps-репозиторію [neo-devops-gitops](https://github.com/sidor91/neo-devops-gitops) і пушить коміт.
4. Argo CD помічає коміт і оновлює Deployment у namespace `django-app`.

Адресу RDS, назву бази й користувача Terraform передає в Argo CD Application як Helm-параметри, а пароль — у Kubernetes Secret. Тому GitOps-репозиторій не містить ні номера акаунта, ні облікових даних.

## Безпека

- **Мережа.** Ноди EKS і база — у приватних підмережах, вихід в інтернет через NAT Gateway. Публічний лише LoadBalancer застосунку Django.
- **Security Groups.** Порт бази 5432 відкрито тільки для security group кластера EKS, яку EKS вішає на керовані ноди. Ні VPC загалом, ні інтернет до бази доступу не мають.
- **Адмінські інтерфейси.** Jenkins, Argo CD, Grafana і Prometheus — сервіси `ClusterIP`, доступні лише через `kubectl port-forward` користувачу з доступом до кластера.
- **IAM за принципом найменших привілеїв** через EKS Pod Identity, без ключів доступу в подах:
  - агенти Jenkins можуть пушити лише в репозиторій ECR проєкту;
  - Cluster Autoscaler змінює лише Auto Scaling Group з тегом цього кластера;
  - драйвер EBS CSI має керовану політику `AmazonEBSCSIDriverPolicy`.
- **Доступ до кластера** — EKS access entries (режим `API`), адміністратор — той, хто створив кластер.
- **Секрети.** Паролі бази, Jenkins і Grafana генерує Terraform (`random_password`), виводи позначені `sensitive`. Токен GitHub передається через `terraform.tfvars` (файл у `.gitignore`) і зберігається лише в Kubernetes Secret.
- **Шифрування.** Сховище RDS зашифроване, стейт Terraform у S3 — з `encrypt = true`, образи в ECR скануються під час push.

## Моніторинг і автомасштабування

- **kube-prometheus-stack** у namespace `monitoring`: Prometheus Operator, Prometheus (метрики зберігаються 3 дні на томі gp3), Grafana, node-exporter і kube-state-metrics. Grafana одразу має дашборди *Kubernetes / Compute Resources / …*, *Node Exporter / Nodes* та інші.
- Цілі control plane, якими керує AWS (etcd, scheduler, controller-manager), і kube-proxy вимкнено, щоб у Prometheus не було цілей у стані `down`.
- **HPA** масштабує Django від 2 до 6 подів за CPU (поріг 70%), метрики дає аддон metrics-server.
- **Cluster Autoscaler** масштабує групу нод від 2 до 4: додає ноду, коли поди не вміщуються (наприклад, під час збірки в Jenkins або коли HPA додає поди), і прибирає ноди, завантажені менше ніж на 50%.

## Структура

```text
final-project/
├── main.tf                 # Провайдери (AWS, Kubernetes, Helm) і підключення модулів
├── backend.tf              # Бекенд S3 + DynamoDB, ключ final-project/terraform.tfstate
├── import.tf               # Імпорт наявних S3-бакета і DynamoDB-таблиці в стейт
├── variables.tf            # Змінні проєкту
├── outputs.tf              # Виводи: адреси, паролі, команди port-forward
├── terraform.tfvars.example
│
├── modules/
│   ├── s3-backend/         # S3-бакет і DynamoDB для стейтів
│   ├── vpc/                # VPC, підмережі, Internet Gateway, NAT, маршрути
│   ├── ecr/                # Репозиторій ECR
│   ├── eks/                # Кластер, ноди, EBS CSI (aws_ebs_csi_driver.tf), Cluster Autoscaler
│   ├── rds/                # RDS або Aurora, Subnet Group, Security Group, Parameter Group
│   ├── jenkins/            # Helm-реліз Jenkins, IAM-роль агентів, job через JCasC
│   ├── argo_cd/            # Helm-реліз Argo CD і чарт charts/ з Application і репозиторієм
│   └── monitoring/         # Helm-реліз kube-prometheus-stack (Prometheus, Grafana) і очищення під час destroy
│
├── charts/
│   └── django-app/         # Helm-чарт застосунку: Deployment, Service, ConfigMap, HPA
│
└── Django/
    ├── app/                # Код Django (config/, manage.py, requirements.txt)
    ├── Dockerfile
    ├── Jenkinsfile         # Pipeline: Kaniko → ECR → GitOps-репозиторій
    └── docker-compose.yaml # Локальний запуск з PostgreSQL і Nginx
```

Чарт `charts/django-app` — копія чарта з GitOps-репозиторію, звідки його бере Argo CD.

## Вимоги

- Terraform ≥ 1.10 (перевірено на 1.17.2), AWS CLI v2, kubectl (потрібен і самому Terraform під час `destroy` модуля `monitoring`), Helm (лише для `helm lint`).
- Користувач AWS з правами на S3, DynamoDB, EC2/VPC, IAM, ECR, EKS і RDS. Перевірялося під користувачем з `AdministratorAccess` (профіль `AWS_PROFILE=neo-admin`). Хто створив кластер, той стає його адміністратором у EKS, тож `kubectl` і `terraform destroy` запускайте від того самого користувача.
- Квота On-Demand Standard vCPU у `us-west-2` — щонайменше 8 (4 ноди по 2 vCPU).
- GitHub fine-grained token з правом **Contents: Read and write** на репозиторій `neo-devops-gitops`.

## Розгортання

### 1. Підготовка середовища

```sh
cd final-project
cp terraform.tfvars.example terraform.tfvars   # вписати ARN користувача IAM і токен GitHub

terraform init
terraform fmt -check -recursive
terraform validate
terraform plan
```

Бакет `neo-devops-tfstate-e7d16225c574d2f8` і таблиця `terraform-locks` у `eu-central-1` уже існують, тож `terraform init` одразу підключає бекенд S3, а `import.tf` додає їх у стейт проєкту. Якщо їх немає (наприклад, після повного `terraform destroy`), див. [Перший запуск з нуля](#перший-запуск-з-нуля).

### 2. Розгортання інфраструктури

```sh
terraform apply
$(terraform output -raw kubeconfig_command)

kubectl get all -n jenkins
kubectl get all -n argocd
kubectl get all -n monitoring
kubectl get all -n django-app
```

`apply` триває близько 30 хвилин: найдовше створюються кластер EKS (~10 хв), RDS (~10 хв) і перший старт Jenkins з плагінами.

### 3. Перевірка доступності

```sh
# Jenkins: http://localhost:8080, логін admin
terraform output -raw jenkins_admin_password
kubectl port-forward svc/jenkins 8080:8080 -n jenkins

# Argo CD: https://localhost:8081 (самопідписаний сертифікат), логін admin
terraform output -raw argocd_admin_password
kubectl port-forward svc/argocd-server 8081:443 -n argocd

# Застосунок Django: публічний LoadBalancer
eval "$(terraform output -raw django_url_command)"   # http://<hostname>/ і http://<hostname>/db/
```

У Jenkins запустіть job `django-app-ci` (або дочекайтеся poll SCM). Після збірки в GitOps-репозиторії з'являється коміт від `Jenkins CI`, Argo CD синхронізує застосунок, і поди Django переходять у `Running`. Сторінка `/db/` показує адресу бази — endpoint RDS.

### 4. Моніторинг і перевірка метрик

```sh
# Grafana: http://localhost:3000, логін admin
terraform output -raw grafana_admin_password
kubectl port-forward svc/grafana 3000:80 -n monitoring

# Prometheus (за потреби): http://localhost:9090
kubectl port-forward svc/kube-prometheus-stack-prometheus 9090:9090 -n monitoring
```

У Grafana: **Dashboards → Kubernetes / Compute Resources / Namespace (Pods)**, namespace `django-app` — CPU і пам'ять подів застосунку; **Node Exporter / Nodes** — стан нод.

Перевірка автомасштабування:

```sh
kubectl get hpa -n django-app
kubectl run load --rm -it --image=busybox:1.37 --restart=Never -n django-app -- \
  sh -c 'while true; do wget -q -O /dev/null http://django-app/; done'
kubectl get hpa,pods -n django-app -w                       # кількість подів зростає
kubectl logs -n kube-system deploy/cluster-autoscaler-aws-cluster-autoscaler --tail=20
```

## Результати перевірки

Перевірено 21.12.2026 в `us-west-2`: Terraform 1.17.2, провайдер AWS 6.75.0, EKS 1.37, профіль AWS з правами адміністратора.

- **`terraform apply`**: `4 imported, 66 added, 0 changed, 0 destroyed` — бакет і таблиця стейтів імпортовані, решта створена з нуля приблизно за 25 хвилин.
- **Namespace `jenkins`, `argocd`, `monitoring`**: усі поди в стані `Running`, сервіси Jenkins, Argo CD, Grafana і Prometheus мають тип `ClusterIP`.
- **Доступ через `kubectl port-forward`** з розділів 3–4: Jenkins (`:8080`), Argo CD (`:8081`, HTTPS), Grafana (`:3000`) і Prometheus (`:9090`) відповідають.
- **CI/CD**: job `django-app-ci` у Jenkins пройшов усі стадії, образ `final-project-ecr:2-819435b` з'явився в ECR, Jenkins закомітив тег у GitOps-репозиторій, Argo CD показує `Synced` / `Healthy`, Deployment використовує цей образ.
- **Застосунок і база**: `http://<LoadBalancer>/` повертає `Django is running.`, `/db/` — `final-project-db…rds.amazonaws.com`, PostgreSQL 17.9. Інстанс RDS не публічний і зашифрований; єдине вхідне правило його security group — TCP 5432 від security group кластера EKS.
- **Видалення**: перший `terraform destroy` завис на namespace `monitoring`. `helm uninstall` видалив prometheus-operator одночасно з ресурсом `Prometheus`, тож фіналізатор `monitoring.coreos.com/status-cleanup` на ньому ніхто не зняв. Тепер модуль `monitoring` містить `terraform_data.prometheus_cleanup`: під час `destroy` він першим видаляє ресурси `Prometheus`, поки оператор ще працює. Повторна перевірка: `terraform destroy -target=module.monitoring` пройшов за 2,5 хвилини без ручних дій.
- **Моніторинг**: Prometheus збирає метрики apiserver, kubelet, node-exporter, kube-state-metrics, CoreDNS, Grafana й себе самого; у Grafana видно навантаження за namespace і подами.
- **HPA**: під навантаженням із 4 подів `busybox` (нескінченний `wget` на сервіс `django-app`) CPU піднявся до 227% від requests, і HPA за 15 секунд збільшив кількість подів 2 → 4 → 6 (максимум).
- **Cluster Autoscaler, scale-down**: після розгортання одна з трьох нод була завантажена на 15% CPU, тому Cluster Autoscaler злив її (drain) і прибрав — лишилося 2 ноди.
- **Cluster Autoscaler, scale-up**: тестовий Deployment із 3 подів по 900m CPU не вмістився на двох нодах (2 поди `Pending`); Cluster Autoscaler збільшив групу нод 2 → 4, і за хвилину всі поди перейшли в `Running`. Після зняття навантаження й видалення тестового Deployment HPA повернув 2 поди, а Cluster Autoscaler — 2 ноди (за ~10 хвилин).

### Скриншоти

Номер AWS-акаунта на скриншотах терміналу замінено на `<ACCOUNT_ID>`.

**`terraform apply` і виводи**

![terraform apply](docs/screenshots/01-terraform-apply.png)

**`kubectl get all -n jenkins` і `-n argocd`**

![Jenkins і Argo CD](docs/screenshots/02-kubectl-jenkins-argocd.png)

**`kubectl get all -n monitoring`**

![Моніторинг](docs/screenshots/02-kubectl-monitoring.png)

**Jenkins: pipeline `django-app-ci` (port-forward на `localhost:8080`)**

![Jenkins](docs/screenshots/03-jenkins-pipeline.png)

**Argo CD: застосунок синхронізовано з комітом Jenkins у GitOps-репозиторії**

![Argo CD](docs/screenshots/04-argocd-gitops.png)

**Django працює з Amazon RDS; базу видно лише з кластера**

![Django, RDS і безпека](docs/screenshots/05-django-rds-security.png)

**Grafana: Kubernetes / Compute Resources / Namespace (Pods), `django-app` під навантаженням**

![Grafana: django-app](docs/screenshots/06-grafana-django-app.png)

**Grafana: Kubernetes / Compute Resources / Cluster**

![Grafana: кластер](docs/screenshots/07-grafana-cluster.png)

**Автомасштабування: HPA і Cluster Autoscaler**

![Автомасштабування](docs/screenshots/08-autoscaling.png)

## Видалення ресурсів

> ⚠️ Невикористані ресурси AWS коштують грошей (EKS, NAT Gateway, RDS, балансувальники). Після перевірки обов'язково видаліть інфраструктуру.

Звичайний `terraform destroy` видалив би й S3-бакет та DynamoDB-таблицю, у яких лежить сам стейт. Щоб бекенд лишився, спочатку приберіть його зі стейту.

Далі видаліть Helm-релізи. Під час видалення Application Argo CD прибирає ресурси застосунку (зокрема балансувальник), а разом із релізами й namespace зникають томи EBS. Якщо VPC почне видалятися раніше, ніж AWS прибере балансувальник, `destroy` зупиниться на `DependencyViolation`.

```sh
terraform state rm module.s3_backend
terraform destroy -target=module.argo_cd -target=module.jenkins -target=module.monitoring
kubectl get svc,pvc -A        # не має лишитися LoadBalancer і PVC
terraform destroy
```

Наступний `terraform apply` знову імпортує бакет і таблицю через `import.tf`.

### Перший запуск з нуля

Якщо бакета й таблиці немає (їх видалив повний `terraform destroy`), спочатку створіть їх з локальним стейтом, а потім перенесіть стейт у S3:

```sh
cd final-project
umask 077
bootstrap_dir=$(mktemp -d)
cp -R main.tf variables.tf outputs.tf terraform.tfvars .terraform.lock.hcl modules charts "$bootstrap_dir/"
terraform -chdir="$bootstrap_dir" init
terraform -chdir="$bootstrap_dir" apply -target=module.s3_backend
cp backend.tf "$bootstrap_dir/"
terraform -chdir="$bootstrap_dir" init -migrate-state -force-copy
terraform init
terraform apply
```

`import.tf` у тимчасову теку не копіюється: імпортувати ще нічого. Після міграції він лише підтверджує, що бакет і таблиця вже в стейті.
