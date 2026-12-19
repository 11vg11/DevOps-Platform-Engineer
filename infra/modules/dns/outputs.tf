# ------------------------------------------------------------------
# outputs.tf: what the ALB Ingress and ExternalDNS need.
# ------------------------------------------------------------------
output "certificate_arn" {
  description = "ARN of the VALIDATED certificate (apex + wildcard)."
  value       = aws_acm_certificate_validation.app.certificate_arn
}

output "zone_id" {
  description = "Route 53 hosted zone ID."
  value       = data.aws_route53_zone.main.zone_id
}

output "zone_arn" {
  description = "Route 53 hosted zone ARN (ExternalDNS permissions are limited to it)."
  value       = data.aws_route53_zone.main.arn
}
