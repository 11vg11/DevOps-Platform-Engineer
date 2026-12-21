# ------------------------------------------------------------------
# outputs.tf: what this module gives back to its caller.
# ------------------------------------------------------------------
output "iam_role_arn" {
  description = "IAM role used by the controller (through Pod Identity)."
  value       = module.pod_identity.iam_role_arn
}
