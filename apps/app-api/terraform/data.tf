# ------------------------------------------------------------------
# data.tf: what the app needs from layer 1 (cluster, domain, certificate).
# Read from infra's state file, so nothing is copied by hand.
# ------------------------------------------------------------------
data "aws_caller_identity" "current" {}

data "terraform_remote_state" "infra" {
  backend = "s3"

  config = {
    bucket = "tfstate-eks-platform-${data.aws_caller_identity.current.account_id}"
    key    = "infra/dev.tfstate"
    region = var.region
  }
}

locals {
  infra = data.terraform_remote_state.infra.outputs
}

# Short-lived (15 min) token for the Kubernetes API, made from our AWS identity.
data "aws_eks_cluster_auth" "this" {
  name = local.infra.cluster_name
}
