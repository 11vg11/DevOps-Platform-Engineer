# ------------------------------------------------------------------
# variables.tf: inputs of the alerting module.
# ------------------------------------------------------------------
variable "namespace" {
  description = "Namespace where Grafana runs (its sidecar watches this one)."
  type        = string
}

variable "grafana_url" {
  description = "Public Grafana URL, used for links in Slack messages."
  type        = string
}

variable "slack_webhook_url" {
  description = "Slack Incoming Webhook URL. Set TF_VAR_slack_webhook_url; never commit it."
  type        = string
  sensitive   = true

  validation {
    condition     = startswith(var.slack_webhook_url, "https://hooks.slack.com/")
    error_message = "Expected a Slack Incoming Webhook URL (https://hooks.slack.com/...)."
  }
}

variable "app_namespace" {
  description = "Namespace of the application the alerts watch."
  type        = string
  default     = "app"
}

variable "cpu_threshold_percent" {
  description = "Alert when a pod uses more than this % of its CPU limit."
  type        = number
  default     = 80
}

variable "memory_threshold_percent" {
  description = "Alert when a pod uses more than this % of its memory limit."
  type        = number
  default     = 80
}

variable "for_duration" {
  description = "How long the condition must hold before the alert fires (avoids flapping)."
  type        = string
  default     = "2m"
}
