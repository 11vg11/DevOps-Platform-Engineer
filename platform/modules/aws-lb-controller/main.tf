# ------------------------------------------------------------------
# main.tf: AWS Load Balancer Controller.
# Watches Ingress objects and creates/deletes ALBs for them.
#
# IAM through EKS Pod Identity: a role with ONLY the load-balancer
# permissions, bound to one service account (kube-system/aws-load-balancer-controller).
# The nodes themselves get no extra AWS permissions.
# ------------------------------------------------------------------
locals {
  namespace       = "kube-system"
  service_account = "aws-load-balancer-controller"
}

module "pod_identity" {
  source  = "terraform-aws-modules/eks-pod-identity/aws"
  version = "~> 2.12"

  name                            = "${var.cluster_name}-aws-lb-controller"
  attach_aws_lb_controller_policy = true

  associations = {
    this = {
      cluster_name    = var.cluster_name
      namespace       = local.namespace
      service_account = local.service_account
    }
  }
}

resource "helm_release" "this" {
  name       = "aws-load-balancer-controller"
  repository = "https://aws.github.io/eks-charts"
  chart      = "aws-load-balancer-controller"
  version    = var.chart_version
  namespace  = local.namespace

  values = [templatefile("${path.module}/../../values/aws-load-balancer-controller.yaml", {
    cluster_name    = var.cluster_name
    region          = var.region
    vpc_id          = var.vpc_id
    service_account = local.service_account
  })]

  # The association must exist BEFORE the pods start: Pod Identity injects
  # credentials when a pod is created, not afterwards.
  depends_on = [module.pod_identity]
}
