# ------------------------------------------------------------------
# outputs.tf
# ------------------------------------------------------------------
output "iam_role_arn" {
  description = "IAM role used by ExternalDNS (through Pod Identity)."
  value       = module.pod_identity.iam_role_arn
}
