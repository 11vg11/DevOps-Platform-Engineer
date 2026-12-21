# ------------------------------------------------------------------
# main.tf: the application (podinfo), deployed with helm_release.
#
# Traffic: user -> Route 53 (app.<domain>, record made by ExternalDNS)
#          -> ALB (HTTPS 443, ACM certificate; HTTP 80 redirects)
#          -> podinfo pods (target-type ip: straight to pod IPs)
# ------------------------------------------------------------------
locals {
  fqdn = "${var.app_host}.${local.infra.domain}"
}

resource "helm_release" "app" {
  name             = "app-api"
  repository       = "https://stefanprodan.github.io/podinfo"
  chart            = "podinfo"
  version          = var.chart_version
  namespace        = "app"
  create_namespace = true

  values = [templatefile("${path.module}/../values/podinfo.yaml", {
    host            = local.fqdn
    certificate_arn = local.infra.certificate_arn
    fullname        = "app-api-podinfo" # <release>-<chart>: the pods' app.kubernetes.io/name
  })]

  wait    = true # the release only succeeds when the pods are Ready
  timeout = 600
}
