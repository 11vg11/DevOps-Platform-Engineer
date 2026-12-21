# ------------------------------------------------------------------
# main.tf: metrics, logs and dashboards (task 3).
#
#   kube-prometheus-stack : Prometheus (metrics) + Grafana (UI)
#                           + kube-state-metrics + node-exporter
#   loki                  : log store (single binary)
#   alloy                 : log collector: pod logs -> Loki
#   ConfigMap             : the app dashboard, loaded by Grafana's sidecar
#
# Grafana is public at https://grafana.<domain> on the SAME ALB as the app
# (ingress group), behind a generated admin password.
# ------------------------------------------------------------------
locals {
  namespace    = "monitoring"
  grafana_host = "grafana.${var.domain}"
  loki_url     = "http://loki.${local.namespace}.svc.cluster.local:3100"
}

resource "kubernetes_namespace_v1" "this" {
  metadata {
    name = local.namespace
  }
}

# Admin password: generated, kept in Terraform state (encrypted S3) and in a
# Kubernetes Secret. Never in git. Read it with:
#   terraform output -raw grafana_admin_password
resource "random_password" "grafana_admin" {
  length  = 24
  special = false
}

resource "kubernetes_secret_v1" "grafana_admin" {
  metadata {
    name      = "grafana-admin"
    namespace = kubernetes_namespace_v1.this.metadata[0].name
  }

  data = {
    admin-user     = "admin"
    admin-password = random_password.grafana_admin.result
  }
}

resource "helm_release" "kube_prometheus_stack" {
  name       = "kube-prometheus-stack"
  repository = "https://prometheus-community.github.io/helm-charts"
  chart      = "kube-prometheus-stack"
  version    = var.kube_prometheus_stack_version
  namespace  = kubernetes_namespace_v1.this.metadata[0].name

  values = [templatefile("${path.module}/../../values/kube-prometheus-stack.yaml", {
    host            = local.grafana_host
    certificate_arn = var.certificate_arn
    admin_secret    = kubernetes_secret_v1.grafana_admin.metadata[0].name
    loki_url        = local.loki_url
  })]

  timeout = 900
}

resource "helm_release" "loki" {
  name       = "loki"
  repository = "https://grafana.github.io/helm-charts"
  chart      = "loki"
  version    = var.loki_version
  namespace  = kubernetes_namespace_v1.this.metadata[0].name

  values = [file("${path.module}/../../values/loki.yaml")]

  timeout = 600
}

resource "helm_release" "alloy" {
  name       = "alloy"
  repository = "https://grafana.github.io/helm-charts"
  chart      = "alloy"
  version    = var.alloy_version
  namespace  = kubernetes_namespace_v1.this.metadata[0].name

  values = [templatefile("${path.module}/../../values/alloy.yaml", {
    loki_push_url = "${local.loki_url}/loki/api/v1/push"
  })]

  depends_on = [helm_release.loki]
}

# Dashboards as code: every JSON file in platform/dashboards/ becomes a
# ConfigMap with the label the Grafana sidecar watches.
resource "kubernetes_config_map_v1" "dashboards" {
  for_each = fileset("${path.module}/../../dashboards", "*.json")

  metadata {
    name      = "dashboard-${trimsuffix(each.value, ".json")}"
    namespace = kubernetes_namespace_v1.this.metadata[0].name
    labels = {
      grafana_dashboard = "1"
    }
  }

  data = {
    (each.value) = file("${path.module}/../../dashboards/${each.value}")
  }
}
