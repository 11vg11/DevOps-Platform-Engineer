# ------------------------------------------------------------------
# providers.tf: AWS, plus Helm and Kubernetes pointed at the EKS cluster.
# ------------------------------------------------------------------
provider "aws" {
  region = var.region # NOT from remote state: reading that state needs this provider (cycle)

  default_tags {
    tags = {
      Project     = "eks-platform"
      Environment = "dev"
      Stack       = "platform"
      ManagedBy   = "terraform"
    }
  }
}

provider "kubernetes" {
  host                   = local.infra.cluster_endpoint
  cluster_ca_certificate = base64decode(local.infra.cluster_certificate_authority_data)
  token                  = data.aws_eks_cluster_auth.this.token
}

provider "helm" {
  kubernetes = {
    host                   = local.infra.cluster_endpoint
    cluster_ca_certificate = base64decode(local.infra.cluster_certificate_authority_data)
    token                  = data.aws_eks_cluster_auth.this.token
  }
}
