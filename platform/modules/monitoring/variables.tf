# ------------------------------------------------------------------
# variables.tf: inputs of the monitoring module.
# ------------------------------------------------------------------
variable "domain" {
  description = "Apex domain. Grafana is served at grafana.<domain>."
  type        = string
}

variable "certificate_arn" {
  description = "ACM certificate for the ALB (the wildcard covers grafana.<domain>)."
  type        = string
}

variable "kube_prometheus_stack_version" {
  description = "Pinned version of the kube-prometheus-stack chart."
  type        = string
}

variable "loki_version" {
  description = "Pinned version of the loki chart."
  type        = string
}

variable "alloy_version" {
  description = "Pinned version of the alloy chart."
  type        = string
}
