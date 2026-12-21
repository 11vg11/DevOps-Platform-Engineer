# ------------------------------------------------------------------
# variables.tf: the inputs of the network module.
# ------------------------------------------------------------------
variable "name" {
  description = "Name prefix for the VPC and its resources (usually the cluster name)."
  type        = string
}

variable "vpc_cidr" {
  description = "VPC address range. Must be a /16: the subnets are carved out of it."
  type        = string
  default     = "10.0.0.0/16"

  validation {
    condition     = can(cidrhost(var.vpc_cidr, 0)) && endswith(var.vpc_cidr, "/16")
    error_message = "vpc_cidr must be a valid /16 range, for example 10.0.0.0/16."
  }
}
