# ------------------------------------------------------------------
# main.tf: ExternalDNS.
# Reads the host of each Ingress (app.<domain>) and creates the Route 53
# record pointing at its ALB; deletes it again when the Ingress goes away.
# Needed because the ALB is created by the controller, so Terraform does
# not know its address when it plans.
# ------------------------------------------------------------------
locals {
  namespace       = "external-dns"
  service_account = "external-dns"
}

module "pod_identity" {
  source  = "terraform-aws-modules/eks-pod-identity/aws"
  version = "~> 2.12"

  name                          = "${var.cluster_name}-external-dns"
  attach_external_dns_policy    = true
  external_dns_hosted_zone_arns = [var.zone_arn] # only our zone

  associations = {
    this = {
      cluster_name    = var.cluster_name
      namespace       = local.namespace
      service_account = local.service_account
    }
  }
}

resource "helm_release" "this" {
  name             = "external-dns"
  repository       = "https://kubernetes-sigs.github.io/external-dns/"
  chart            = "external-dns"
  version          = var.chart_version
  namespace        = local.namespace
  create_namespace = true

  values = [templatefile("${path.module}/../../values/external-dns.yaml", {
    region          = var.region
    domain          = var.domain
    owner_id        = var.cluster_name
    service_account = local.service_account
  })]

  depends_on = [module.pod_identity]
}
