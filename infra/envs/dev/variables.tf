# ------------------------------------------------------------------
# variables.tf: inputs for the dev environment of layer 1.
# Values: defaults below, overridden by terraform.tfvars (git-ignored).
# ------------------------------------------------------------------
variable "region" {
  description = "AWS region for the whole layer."
  type        = string
  default     = "eu-central-1"
}

variable "cluster_name" {
  description = "EKS cluster name; also the name prefix for the VPC and other resources."
  type        = string
  default     = "eks-platform"
}

variable "vpc_cidr" {
  description = "VPC address range (a /16)."
  type        = string
  default     = "10.0.0.0/16"
}
