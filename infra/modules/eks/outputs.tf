# ------------------------------------------------------------------
# outputs.tf: what layers 2 and 3 need to talk to the cluster.
# ------------------------------------------------------------------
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
