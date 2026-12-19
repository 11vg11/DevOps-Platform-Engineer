# ------------------------------------------------------------------
# providers.tf: how this stack connects to AWS.
# Credentials come from the AWS CLI login (AWS_PROFILE), never from code.
# ------------------------------------------------------------------
provider "aws" {
  region = "eu-central-1"

  # Added to every resource this stack creates: easy to find and to track cost
  default_tags {
    tags = {
      Project   = "eks-platform"
      ManagedBy = "terraform"
      Stack     = "bootstrap"
    }
  }
}
