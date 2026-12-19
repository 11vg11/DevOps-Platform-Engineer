# ------------------------------------------------------------------
# providers.tf: the AWS connection for layer 1, configured ONCE here.
# Every module called from main.tf (network, eks, dns) uses it, which is
# why the modules themselves contain no region.
# Credentials: your AWS_PROFILE, never in code.
# ------------------------------------------------------------------
provider "aws" {
  region = var.region

  default_tags {
    tags = {
      Project     = var.cluster_name
      Environment = "dev"
      Stack       = "infra"
      ManagedBy   = "terraform"
    }
  }
}
