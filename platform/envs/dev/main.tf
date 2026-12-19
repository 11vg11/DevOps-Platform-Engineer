# ------------------------------------------------------------------
# main.tf: platform add-ons, installed with helm_release.
#   aws-lb-controller : Ingress -> ALB (public HTTPS)
#   external-dns      : Ingress host -> Route 53 record
# (monitoring and alerting are added in the next steps)
# ------------------------------------------------------------------
module "aws_lb_controller" {
  source = "../../modules/aws-lb-controller"

  cluster_name  = local.infra.cluster_name
  region        = local.infra.region
  vpc_id        = local.infra.vpc_id
  chart_version = "3.8.0"
}

module "external_dns" {
  source = "../../modules/external-dns"

  cluster_name  = local.infra.cluster_name
  region        = local.infra.region
  domain        = local.infra.domain
  zone_arn      = local.infra.zone_arn
  chart_version = "1.24.0"
}
