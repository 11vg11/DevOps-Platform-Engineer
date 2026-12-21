# ------------------------------------------------------------------
# versions.tf: providers this module needs. The caller (envs/dev)
# configures them; a module only declares its requirements.
# ------------------------------------------------------------------
terraform {
  required_version = ">= 1.10"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
}
