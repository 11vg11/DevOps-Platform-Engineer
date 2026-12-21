# ------------------------------------------------------------------
# main.tf: alerts to Slack (task 4), provisioned into Grafana.
#
# Grafana's alert sidecar loads every ConfigMap/Secret labelled
# grafana_alert=1:
#   Secret    : Slack contact point + notification policy. A Secret,
#               because it holds the webhook URL (a credential).
#   ConfigMap : the alert rules (no secrets, readable by anyone).
#
# The webhook comes from TF_VAR_slack_webhook_url (git-ignored .env);
# it is never written to a file in the repository.
# ------------------------------------------------------------------
resource "kubernetes_secret_v1" "slack" {
  metadata {
    name      = "grafana-alerting-slack"
    namespace = var.namespace
    labels = {
      grafana_alert = "1"
    }
  }

  data = {
    "slack.yaml" = templatefile("${path.module}/../../values/grafana-contact-point.yaml", {
      webhook_url = var.slack_webhook_url
      grafana_url = var.grafana_url
    })
  }
}

resource "kubernetes_config_map_v1" "rules" {
  metadata {
    name      = "grafana-alert-rules"
    namespace = var.namespace
    labels = {
      grafana_alert = "1"
    }
  }

  data = {
    "rules.yaml" = templatefile("${path.module}/../../values/grafana-alert-rules.yaml", {
      cpu_threshold    = var.cpu_threshold_percent
      memory_threshold = var.memory_threshold_percent
      for_duration     = var.for_duration
      app_namespace    = var.app_namespace
    })
  }
}
