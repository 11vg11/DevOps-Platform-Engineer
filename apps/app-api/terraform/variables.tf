# ------------------------------------------------------------------
# variables.tf
# ------------------------------------------------------------------
variable "region" {
  description = "AWS region (same as layer 1)."
  type        = string
  default     = "eu-central-1"
}

variable "app_host" {
  description = "Subdomain the app is served on (app -> app.<domain>)."
  type        = string
  default     = "app"
}

variable "chart_version" {
  description = "Pinned version of the podinfo Helm chart."
  type        = string
  default     = "7.0.0"
}
