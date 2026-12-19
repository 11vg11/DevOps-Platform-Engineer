# ------------------------------------------------------------------
# outputs.tf
# ------------------------------------------------------------------
output "aws_lb_controller_role_arn" {
  description = "IAM role of the AWS Load Balancer Controller."
  value       = module.aws_lb_controller.iam_role_arn
}

output "external_dns_role_arn" {
  description = "IAM role of ExternalDNS."
  value       = module.external_dns.iam_role_arn
}
