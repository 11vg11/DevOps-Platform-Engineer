# ------------------------------------------------------------------
# outputs.tf: values this stack prints after apply, for people and other stacks.
# ------------------------------------------------------------------
output "state_bucket" {
  description = "S3 bucket for remote state: put it in backend.hcl."
  value       = aws_s3_bucket.tfstate.id
}

output "zone_id" {
  description = "Route 53 hosted zone ID."
  value       = aws_route53_zone.main.zone_id
}

output "name_servers" {
  description = "Set these 4 nameservers at GoDaddy (manual step, once)."
  value       = aws_route53_zone.main.name_servers
}

output "github_plan_role_arn" {
  description = "Role for the terraform-plan workflow: store it as the GitHub secret AWS_PLAN_ROLE_ARN."
  value       = aws_iam_role.github_plan.arn
}
