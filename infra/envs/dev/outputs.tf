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
