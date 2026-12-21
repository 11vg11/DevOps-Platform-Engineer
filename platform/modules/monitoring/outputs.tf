# ------------------------------------------------------------------
# outputs.tf: what this module gives back to its caller.
# ------------------------------------------------------------------
output "namespace" {
  description = "Namespace of the monitoring stack (the alerting module writes into it)."
  value       = kubernetes_namespace_v1.this.metadata[0].name
}

output "grafana_url" {
  description = "Public Grafana URL."
  value       = "https://${local.grafana_host}"
}

output "grafana_admin_password" {
  description = "Grafana admin password (user: admin)."
  value       = random_password.grafana_admin.result
  sensitive   = true
}
