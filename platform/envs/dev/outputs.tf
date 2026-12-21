# ------------------------------------------------------------------
# outputs.tf: layer 2 results (Grafana URL and password, controller IAM roles).
# ------------------------------------------------------------------
output "aws_lb_controller_role_arn" {
  description = "IAM role of the AWS Load Balancer Controller."
  value       = module.aws_lb_controller.iam_role_arn
}

output "external_dns_role_arn" {
  description = "IAM role of ExternalDNS."
  value       = module.external_dns.iam_role_arn
}

output "grafana_url" {
  description = "Grafana (user: admin)."
  value       = module.monitoring.grafana_url
}

output "grafana_admin_password" {
  description = "Grafana admin password: terraform output -raw grafana_admin_password"
  value       = module.monitoring.grafana_admin_password
  sensitive   = true
}
