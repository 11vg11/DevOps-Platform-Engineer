# ------------------------------------------------------------------
# outputs.tf: layer 1 results. Layers 2 and 3 read them through
# terraform_remote_state, so their names are a contract: rename with care.
# ------------------------------------------------------------------
output "region" {
  description = "AWS region of the layer."
  value       = var.region
}

output "vpc_id" {
  description = "ID of the VPC."
  value       = module.network.vpc_id
}

output "private_subnet_ids" {
  description = "Private subnets: EKS nodes and pods."
  value       = module.network.private_subnet_ids
}

output "cluster_name" {
  description = "EKS cluster name."
  value       = module.eks.cluster_name
}

output "cluster_endpoint" {
  description = "Kubernetes API endpoint."
  value       = module.eks.cluster_endpoint
}

output "cluster_certificate_authority_data" {
  description = "Base64 CA certificate of the cluster API."
  value       = module.eks.cluster_certificate_authority_data
}

output "domain" {
  description = "Apex domain."
  value       = var.domain
}

output "zone_id" {
  description = "Route 53 hosted zone ID."
  value       = module.dns.zone_id
}

output "zone_arn" {
  description = "Route 53 hosted zone ARN."
  value       = module.dns.zone_arn
}

output "certificate_arn" {
  description = "Validated ACM certificate for the ALB (apex + wildcard)."
  value       = module.dns.certificate_arn
}

output "kubeconfig_command" {
  description = "Run this to point kubectl at the cluster."
  value       = "aws eks update-kubeconfig --name ${module.eks.cluster_name} --region ${var.region}"
}
