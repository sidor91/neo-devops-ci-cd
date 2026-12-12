# Argo CD з офіційного Helm-чарта
resource "helm_release" "argo_cd" {
  name             = "argo-cd"
  repository       = "https://argoproj.github.io/argo-helm"
  chart            = "argo-cd"
  version          = var.chart_version
  namespace        = var.namespace
  create_namespace = true

  values = [file("${path.module}/values.yaml")]

  timeout = 900
  wait    = true
}

# Namespace і секрети застосунку створює Terraform.
# Argo CD рендерить чарт через helm template без доступу до кластера, тому
# генерувати секрет у чарті через lookup не можна: він змінювався б при кожній синхронізації.
resource "kubernetes_namespace_v1" "app" {
  metadata {
    name = var.app_namespace
  }
}

resource "random_password" "django_secret_key" {
  length  = 50
  special = false
}

resource "random_password" "postgres" {
  length  = 32
  special = false
}

resource "kubernetes_secret_v1" "app" {
  metadata {
    name      = "${var.app_name}-secret"
    namespace = kubernetes_namespace_v1.app.metadata[0].name
  }

  data = {
    DJANGO_SECRET_KEY = random_password.django_secret_key.result
    POSTGRES_PASSWORD = random_password.postgres.result
  }
}

# Локальний чарт charts/ створює репозиторій і Application в Argo CD
resource "helm_release" "argo_apps" {
  name      = "argo-apps"
  chart     = "${path.module}/charts"
  namespace = var.namespace

  values = [yamlencode({
    repositories = [{
      name = "gitops"
      url  = var.app_repo_url
    }]

    applications = [{
      name           = var.app_name
      repoURL        = var.app_repo_url
      targetRevision = var.app_target_revision
      path           = var.app_path
      namespace      = kubernetes_namespace_v1.app.metadata[0].name
      helm = {
        parameters = [
          { name = "image.repository", value = var.image_repository },
          { name = "secrets.existingSecret", value = kubernetes_secret_v1.app.metadata[0].name },
        ]
      }
    }]
  })]

  # helm uninstall чекає, поки Argo CD видалить ресурси застосунку (LoadBalancer, том EBS)
  wait = true

  depends_on = [helm_release.argo_cd]
}

# Початковий пароль admin генерує сам Argo CD
data "kubernetes_secret_v1" "initial_admin" {
  metadata {
    name      = "argocd-initial-admin-secret"
    namespace = helm_release.argo_cd.namespace
  }
}
