# ------------------------------------------------------------------
# terraform.tf: required Terraform and provider versions.
# Pinning protects the stack from breaking changes in new releases;
# the exact provider build is recorded in .terraform.lock.hcl (committed).
# ------------------------------------------------------------------
terraform {
  required_version = ">= 1.10" # 1.10+ has native S3 state locking

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0" # any 6.x, never 7.0 (a major version can break things)
    }
  }
}
