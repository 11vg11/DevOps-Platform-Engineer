# ------------------------------------------------------------------
# outputs.tf: what the network module gives back to its caller.
# The EKS module needs the VPC ID and the private subnets.
# ------------------------------------------------------------------
output "vpc_id" {
  description = "ID of the VPC."
  value       = module.vpc.vpc_id
}

output "private_subnet_ids" {
  description = "Private subnets (one per AZ): EKS nodes and pods."
  value       = module.vpc.private_subnets
}

output "public_subnet_ids" {
  description = "Public subnets (one per AZ): ALB and NAT gateway."
  value       = module.vpc.public_subnets
}

output "azs" {
  description = "Availability Zones in use."
  value       = local.azs
}
