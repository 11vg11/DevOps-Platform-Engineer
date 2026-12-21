# ------------------------------------------------------------------
# versions.tf: providers this module needs (configured by the caller).
# ------------------------------------------------------------------
terraform {
  required_version = ">= 1.10"

  required_providers {
    kubernetes = {
      source  = "hashicorp/kubernetes"
      version = "~> 3.0"
    }
  }
}
