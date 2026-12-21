# ------------------------------------------------------------------
# variables.tf: inputs of the AWS Load Balancer Controller module.
# ------------------------------------------------------------------
variable "cluster_name" {
  description = "EKS cluster name."
  type        = string
}

variable "region" {
  description = "AWS region (passed to the controller so it does not depend on the instance metadata service)."
  type        = string
}

variable "vpc_id" {
  description = "VPC the controller creates load balancers in."
  type        = string
}

variable "chart_version" {
  description = "Pinned version of the eks/aws-load-balancer-controller Helm chart."
  type        = string
}
