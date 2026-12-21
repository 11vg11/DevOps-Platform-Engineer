# ------------------------------------------------------------------
# outputs.tf: layer 3 results (app URL, health check ID).
# ------------------------------------------------------------------
output "app_url" {
  description = "Public URL of the app."
  value       = "https://${local.fqdn}"
}

output "health_check_id" {
  description = "Route 53 health check ID (console: Route 53 -> Health checks)."
  value       = aws_route53_health_check.app.id
}
