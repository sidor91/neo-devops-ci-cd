# Домашнє завдання 8–9 · CI/CD з Jenkins, Helm, Terraform і Argo CD

Terraform створює в AWS кластер EKS і встановлює в нього Jenkins та Argo CD через Helm. Jenkins збирає Docker-образ Django з [уроку 4](../lesson-4/) через Kaniko, пушить його в Amazon ECR і записує новий тег у `values.yaml` окремого GitOps-репозиторію [sidor91/neo-devops-gitops](https://github.com/sidor91/neo-devops-gitops). Argo CD стежить за цим репозиторієм і сам синхронізує застосунок у кластері.

## Схема CI/CD

```mermaid
flowchart LR
    dev([git push у lesson-8-9]) --> src[(GitHub<br/>neo-devops-ci-cd)]
    src -- pollSCM кожні 5 хв --> jenkins

    subgraph eks[EKS lesson-8-9-eks]
        subgraph jenkins[Jenkins]
            direction TB
            k[Kaniko<br/>збирає образ] --> g[git<br/>оновлює image.tag]
        end
        argo[Argo CD<br/>Application django-app]
        app[django-app<br/>Deployment, HPA, PostgreSQL]
    end

    k -- push образу --> ecr[(Amazon ECR<br/>lesson-8-9-ecr)]
    g -- commit + push у main --> gitops[(GitHub<br/>neo-devops-gitops)]
    gitops -- Argo CD бачить новий коміт --> argo
    argo -- helm template + sync --> app
    ecr -- pull образу --> app
```

1. Розробник пушить зміни в гілку `lesson-8-9` цього репозиторію.
2. Job `django-app-ci` у Jenkins щоп'ять хвилин перевіряє гілку (pollSCM) і запускає [`Jenkinsfile`](Jenkinsfile). Збірку можна запустити й вручну.
3. Pipeline запускається в поді-агенті Kubernetes з двома контейнерами:
   - `kaniko` збирає образ із `lesson-4/Dockerfile` без Docker-демона і пушить його в ECR з тегами `<BUILD_NUMBER>-<короткий SHA>` і `latest`. Права на ECR под отримує через EKS Pod Identity;
   - `git` клонує GitOps-репозиторій, змінює `image.tag` у `charts/django-app/values.yaml`, комітить і пушить у `main`.
4. Argo CD щохвилини перевіряє GitOps-репозиторій, бачить новий коміт і виконує sync: Deployment отримує новий образ, і поди оновлюються по черзі.

## Що створює Terraform

| Модуль | Ресурси |
| --- | --- |
| `s3-backend` | S3-бакет і таблиця DynamoDB для стану Terraform (`eu-central-1`), ключ `lesson-8-9/terraform.tfstate`. |
| `vpc` | VPC `10.0.0.0/16` у `us-west-2`: три публічні та три приватні підмережі, Internet Gateway, NAT Gateway. |
| `ecr` | Репозиторій `lesson-8-9-ecr` зі скануванням образів під час push. |
| `eks` | Кластер `lesson-8-9-eks`, дві ноди `c7i-flex.large` у приватних підмережах, аддони `vpc-cni`, `kube-proxy`, `coredns`, `metrics-server`, `eks-pod-identity-agent`. У `aws_ebs_csi_driver.tf` — драйвер EBS CSI з роллю через Pod Identity і StorageClass `gp3` за замовчуванням. |
| `jenkins` | Namespace `jenkins`, Secret з токеном GitHub, IAM-роль агентів з правом push в ECR, Helm-реліз `jenkins/jenkins`. Через JCasC створюються облікові дані `github-token` і pipeline-job `django-app-ci`. |
| `argo_cd` | Helm-реліз `argo/argo-cd`; namespace `django-app` і Secret застосунку; Helm-реліз локального чарта `charts/`, який створює репозиторій і Application `django-app` в Argo CD. |

Ноди `c7i-flex.large` (2 vCPU, 4 GiB, до 29 подів). На `t3.small` вміщується лише 11 подів, а Jenkins, Argo CD, Django з PostgreSQL і системні поди разом потребують близько 30. `t3.medium` недоступний в акаунтах на плані AWS Free Tier, а `c7i-flex.large` доступний.

## Структура

```text
lesson-8-9/
├── main.tf                 # Провайдери (AWS, Kubernetes, Helm) і модулі
├── backend.tf              # Бекенд S3 + DynamoDB
├── variables.tf            # ARN для ECR, токен GitHub, адреси репозиторіїв
├── outputs.tf              # URL і паролі Jenkins та Argo CD, дані кластера
├── Jenkinsfile             # Pipeline: Kaniko → ECR → оновлення тегу в GitOps-репозиторії
├── modules/
│   ├── s3-backend/         # S3-бакет і DynamoDB
│   ├── vpc/                # VPC, підмережі, IGW, NAT, маршрути
│   ├── ecr/                # Репозиторій ECR
│   ├── eks/
│   │   ├── eks.tf                 # Кластер, ноди, аддони
│   │   ├── aws_ebs_csi_driver.tf  # Драйвер EBS CSI і StorageClass gp3
│   │   ├── variables.tf
│   │   └── outputs.tf
│   ├── jenkins/
│   │   ├── jenkins.tf      # Namespace, Secret GitHub, IAM-роль агентів, helm_release
│   │   ├── variables.tf
│   │   ├── providers.tf
│   │   ├── values.yaml     # LoadBalancer, плагіни, JCasC: credentials і job
│   │   └── outputs.tf
│   └── argo_cd/
│       ├── argo_cd.tf      # helm_release Argo CD, Secret застосунку, helm_release argo-apps
│       ├── variables.tf
│       ├── providers.tf
│       ├── values.yaml     # LoadBalancer, server.insecure, без dex і notifications
│       ├── outputs.tf
│       └── charts/         # Чарт, що створює об'єкти Argo CD
│           ├── Chart.yaml
│           ├── values.yaml
│           └── templates/
│               ├── application.yaml
│               └── repository.yaml
└── charts/
    └── django-app/         # Чарт застосунку; та сама копія лежить у neo-devops-gitops
```

### Зміни в чарті django-app порівняно з уроком 7

- Argo CD рендерить чарт командою `helm template` без доступу до кластера, тому функція `lookup` не працює. Якби чарт сам генерував секрет, при кожній синхронізації пароль PostgreSQL змінювався б. Тепер Secret із `DJANGO_SECRET_KEY` і `POSTGRES_PASSWORD` створює Terraform, а чарт отримує його назву через `secrets.existingSecret`.
- PostgreSQL використовує StorageClass `gp3`, створений Terraform, а не власний.
- `image.repository` передає Application як Helm-параметр із Terraform, а `image.tag` у `values.yaml` оновлює Jenkins.

## Вимоги

- Terraform ≥ 1.10 (перевірено на 1.17.2), AWS CLI v2, kubectl, Helm.
- Облікові дані AWS з правами на S3, DynamoDB, EC2/VPC, IAM, ECR та EKS.
- GitHub fine-grained token для репозиторію `neo-devops-gitops` з правом **Contents: Read and write**. Jenkins пушить ним оновлений тег.
- Гілка `lesson-8-9` має бути запушена на GitHub, бо Jenkins бере `Jenkinsfile` і `Dockerfile` звідти.

## 1. Застосування Terraform

```sh
cd lesson-8-9
export TF_VAR_ecr_access_principal_arn="$(aws sts get-caller-identity --query Arn --output text)"
export TF_VAR_github_token="<GitHub token>"   # або: read -s TF_VAR_github_token && export TF_VAR_github_token

terraform init
terraform fmt -check -recursive
terraform validate
terraform plan -out=lesson-8-9.tfplan
terraform apply lesson-8-9.tfplan
```

Якщо бакета зі стейтами ще немає, спочатку створіть його так, як описано в [README уроку 7](../lesson-7/README.md#перший-запуск-бекенд-стейтів).

Якщо бакет і таблиця вже існують з попередніх уроків, а стан `lesson-8-9` порожній, імпортуйте їх, інакше `apply` спробує створити їх повторно. Звичайний `terraform import` тут не спрацює, бо провайдери Kubernetes і Helm залежать від ще не створеного кластера, тому використовуються блоки `import`:

```sh
cat > imports_tmp.tf <<'EOF'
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
EOF
terraform apply -target=module.s3_backend   # 4 to import, 0 to add
rm imports_tmp.tf
```

Створення кластера займає близько 15 хвилин, установка Jenkins — ще 3–5 хвилин, бо під час першого старту він завантажує плагіни.

```sh
$(terraform output -raw kubeconfig_command)
kubectl get nodes
kubectl get pods -n jenkins
kubectl get pods -n argocd
```

## 2. Перевірка Jenkins job

```sh
$(terraform output -raw jenkins_url_command)   # http://<hostname ELB Jenkins>
terraform output -raw jenkins_admin_password
```

Якщо браузер примусово відкриває адресу балансувальника через HTTPS (режим HTTPS-Only у Chrome), відкрийте Jenkins через `kubectl port-forward -n jenkins svc/jenkins 8080:80` за адресою `http://localhost:8080`.

1. Відкрийте URL Jenkins і увійдіть як `admin` з паролем із `terraform output`.
2. Job `django-app-ci` уже створено через JCasC. Відкрийте його і натисніть **Build with Parameters → Build**. Значення параметрів за замовчуванням задав Terraform. Далі job запускатиметься сам після нових комітів у `lesson-8-9`.
3. У логах збірки мають бути етапи `Build & Push` (Kaniko пушить образ в ECR) і `Update GitOps repo` (коміт у `neo-devops-gitops`).

Перевірка результату:

```sh
aws ecr describe-images --region us-west-2 --repository-name lesson-8-9-ecr \
  --query 'sort_by(imageDetails,&imagePushedAt)[].imageTags' --output text
git ls-remote https://github.com/sidor91/neo-devops-gitops.git main
curl -s https://raw.githubusercontent.com/sidor91/neo-devops-gitops/main/charts/django-app/values.yaml | grep -A3 '^image:'
```

## 3. Результат в Argo CD

```sh
$(terraform output -raw argocd_url_command)   # http://<hostname ELB Argo CD>
terraform output -raw argocd_admin_password
```

Так само можна скористатися `kubectl port-forward -n argocd svc/argo-cd-argocd-server 8081:80` і `http://localhost:8081`.

Увійдіть як `admin`. Application `django-app` має бути в стані **Synced** і **Healthy**, а в його параметрах видно поточний `image.tag`. Після кожної збірки Jenkins Argo CD протягом хвилини показує новий коміт GitOps-репозиторію і перезапускає поди з новим образом.

Те саме з консолі:

```sh
kubectl get applications -n argocd
kubectl get application django-app -n argocd \
  -o jsonpath='{.status.sync.status} {.status.health.status} {.status.sync.revision}{"\n"}'
kubectl get deploy django-app -n django-app -o jsonpath='{.spec.template.spec.containers[0].image}{"\n"}'
kubectl get pods,svc,hpa -n django-app

LB_HOST=$(kubectl get svc django-app -n django-app -o jsonpath='{.status.loadBalancer.ingress[0].hostname}')
curl -fsS "http://$LB_HOST/"   # Django is running.
```

## Результати перевірки

Перевірено 12.12.2026 у кластері `lesson-8-9-eks` (Kubernetes 1.37, дві ноди `c7i-flex.large`):

- `terraform apply` встановив Jenkins (чарт 5.15.5) і Argo CD (чарт 10.20.9). Job `django-app-ci` і облікові дані `github-token` з'явилися в Jenkins автоматично через JCasC, без ручного налаштування.
- **Збірка #1** запустилася сама через pollSCM одразу після старту Jenkins. Kaniko зібрав образ і запушив його в ECR як `1-97fba9e`. Права на ECR він отримав через EKS Pod Identity, без ключів доступу. Jenkins закомітив тег у `neo-devops-gitops` (`150a1ce`).
- **Збірка #2** запустилася сама після push коміту `5f339da` у `lesson-8-9` («Started by an SCM change») і тривала 25 секунд. Образ `2-5f339da` потрапив в ECR, коміт `7da7eae` — у `main` GitOps-репозиторію.
- **Argo CD** через ~30 секунд після коміту Jenkins показав `Synced` до `main (7da7eae)` і `Healthy`, а Deployment перейшов на образ `lesson-8-9-ecr:2-5f339da` без ручного sync.
- Два поди Django і под PostgreSQL у стані `Running`, PVC на `gp3` у стані `Bound`, HPA 2–6 подів. `curl http://<hostname ELB>/` повертає `Django is running.`

### Скриншоти

Номер AWS-акаунта на скриншотах терміналу замінено на `<ACCOUNT_ID>`.

**Ресурси Terraform**

![terraform output](docs/screenshots/01-terraform.png)

**Ноди EKS, Jenkins і Argo CD**

![Ноди та поди Jenkins і Argo CD](docs/screenshots/02-cluster.png)

**Jenkins: Stage View job `django-app-ci`** — обидві збірки успішні, етапи `Build & Push` і `Update GitOps repo`

![Jenkins Stage View](docs/screenshots/07-jenkins-stage-view.png)

**Jenkins: лог збірки #2** — запуск через SCM, push образу Kaniko в ECR, коміт і push у GitOps-репозиторій

![Лог збірки Jenkins](docs/screenshots/08-jenkins-build.png)

**Образи в ECR**

![Образи в ECR](docs/screenshots/03-ecr.png)

**Коміти Jenkins у GitOps-репозиторії**

![Коміти в neo-devops-gitops](docs/screenshots/04-gitops.png)

**Argo CD: Application `django-app` синхронізовано з комітом Jenkins**

![Argo CD UI](docs/screenshots/09-argocd-ui.png)

![Argo CD з консолі](docs/screenshots/05-argocd-cli.png)

**Доступ до Django через LoadBalancer**

![curl до ELB](docs/screenshots/06-curl.png)

## 4. Видалення ресурсів

Спочатку видаліть Jenkins і Argo CD. Під час видалення Application Argo CD прибирає ресурси застосунку, а разом із Helm-релізами зникають балансувальники й томи EBS. Якщо цього не зробити, `terraform destroy` не зможе видалити VPC.

```sh
terraform destroy -target=module.argo_cd -target=module.jenkins
kubectl get svc,pvc -A   # не має лишитися LoadBalancer і PVC
terraform destroy -target=module.eks -target=module.ecr -target=module.vpc
```

Бакет і таблиця стейтів лишаються, бо їх використовують інші уроки.
