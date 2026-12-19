# ------------------------------------------------------------------
# variables.tf
# ------------------------------------------------------------------
variable "region" {
  description = "AWS region (same as layer 1)."
  type        = string
  default     = "eu-central-1"
}
