# ------------------------------------------------------------------
# variables.tf: inputs of layer 2. Everything else comes from layer 1 (data.tf).
# ------------------------------------------------------------------
variable "region" {
  description = "AWS region (same as layer 1)."
  type        = string
  default     = "eu-central-1"
}

variable "slack_webhook_url" {
  description = "Slack Incoming Webhook for alerts. Set TF_VAR_slack_webhook_url (from .env); never commit it."
  type        = string
  sensitive   = true
}
