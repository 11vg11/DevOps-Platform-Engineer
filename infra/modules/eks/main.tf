# ------------------------------------------------------------------
# main.tf: the EKS cluster and its Spot node group
# (wraps terraform-aws-modules/eks, v21 variable names).
#
# - Control plane: managed by AWS. API reachable publicly ONLY from
#   admin_cidrs, and privately from inside the VPC (nodes use that).
# - Nodes: 1 managed node group, 2 x Spot, t3.medium / t3a.medium
#   (2 vCPU, 4 GiB, 17 pods per node: smallest size that fits the app
#   plus Prometheus, Grafana and Loki; *.small allows only 11 pods).
# ------------------------------------------------------------------
module "eks" {
  source  = "terraform-aws-modules/eks/aws"
  version = "~> 21.30"

  name               = var.cluster_name
  kubernetes_version = var.kubernetes_version

  endpoint_public_access       = true
  endpoint_public_access_cidrs = var.admin_cidrs
  endpoint_private_access      = true

  # The identity running Terraform gets cluster-admin through an EKS access entry
  enable_cluster_creator_admin_permissions = true

  # Pods get AWS access through EKS Pod Identity (see platform/modules), so
  # the IRSA OpenID Connect provider would be an unused IAM trust endpoint.
  enable_irsa = false

  vpc_id     = var.vpc_id
  subnet_ids = var.subnet_ids

  addons = {
    vpc-cni = {
      before_compute = true # networking must exist before nodes join
    }
    eks-pod-identity-agent = {
      before_compute = true # lets pods (LB Controller, ExternalDNS) get IAM roles
    }
    kube-proxy = {}
    coredns    = {}
  }

  eks_managed_node_groups = {
    spot = {
      ami_type       = "AL2023_x86_64_STANDARD" # Amazon Linux 2023 (AL2 is end-of-life)
      capacity_type  = "SPOT"
      instance_types = var.instance_types

      min_size     = var.node_count
      max_size     = var.node_count
      desired_size = var.node_count

      labels = {
        lifecycle = "spot"
      }
    }
  }
}
