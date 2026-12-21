# ------------------------------------------------------------------
# main.tf: platform add-ons, installed with helm_release.
#   aws-lb-controller : Ingress -> ALB (public HTTPS)
#   external-dns      : Ingress host -> Route 53 record
#   monitoring        : Prometheus, Grafana, Loki, Alloy, app dashboard
#   alerting          : CPU and memory alert rules -> Slack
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

module "monitoring" {
  source = "../../modules/monitoring"

  domain          = local.infra.domain
  certificate_arn = local.infra.certificate_arn

  kube_prometheus_stack_version = "96.9.1"
  loki_version                  = "7.7.0"
  alloy_version                 = "1.17.0"

  # The LB Controller's webhook must be up before Services/Ingresses are
  # created, or the Helm install fails.
  depends_on = [module.aws_lb_controller, module.external_dns]
}

module "alerting" {
  source = "../../modules/alerting"

  namespace         = module.monitoring.namespace
  grafana_url       = module.monitoring.grafana_url
  slack_webhook_url = var.slack_webhook_url
}
