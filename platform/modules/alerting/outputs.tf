# ------------------------------------------------------------------
# outputs.tf: what this module gives back to its caller.
# ------------------------------------------------------------------
output "rules_config_map" {
  description = "ConfigMap holding the Grafana alert rules."
  value       = kubernetes_config_map_v1.rules.metadata[0].name
}
