# ------------------------------------------------------------------
# variables.tf: the inputs of the EKS module.
# ------------------------------------------------------------------
variable "cluster_name" {
  description = "EKS cluster name."
  type        = string
}

variable "kubernetes_version" {
  description = "Kubernetes version. Use one in STANDARD support (extended support costs 6x more)."
  type        = string
}

variable "vpc_id" {
  description = "VPC for the cluster (from the network module)."
  type        = string
}

variable "subnet_ids" {
  description = "Private subnets for the control plane ENIs and the nodes (from the network module)."
  type        = list(string)
}

variable "admin_cidrs" {
  description = "CIDRs allowed to reach the public Kubernetes API endpoint (your IP as x.x.x.x/32)."
  type        = list(string)

  validation {
    condition     = length(var.admin_cidrs) > 0 && !contains(var.admin_cidrs, "0.0.0.0/0")
    error_message = "Set at least one CIDR, and never open the API to 0.0.0.0/0."
  }
}

variable "instance_types" {
  description = "Spot instance types. Several types of the same size improve Spot availability."
  type        = list(string)
  default     = ["t3.medium", "t3a.medium"]
}

variable "node_count" {
  description = "Number of Spot nodes (min = max = desired)."
  type        = number
  default     = 2
}
