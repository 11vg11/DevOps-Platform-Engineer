# ------------------------------------------------------------------
# healthcheck.tf: external health check (task 5).
# Route 53 checkers in several AWS regions call
# https://app.<domain>/healthz every 30 s, from OUTSIDE the cluster.
# 3 failures in a row mark the endpoint unhealthy.
# ------------------------------------------------------------------
resource "aws_route53_health_check" "app" {
  fqdn              = local.fqdn
  type              = "HTTPS"
  port              = 443
  resource_path     = "/healthz"
  request_interval  = 30
  failure_threshold = 3
  measure_latency   = true
  enable_sni        = true

  tags = {
    Name = "${local.fqdn}-healthz"
  }

  depends_on = [helm_release.app]
}
