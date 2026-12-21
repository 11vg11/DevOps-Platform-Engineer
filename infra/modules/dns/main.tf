# ------------------------------------------------------------------
# main.tf: TLS certificate for the app, from AWS Certificate Manager.
# One certificate for the apex and *.domain (app.<domain>, grafana.<domain>…),
# validated by DNS records in the Route 53 zone. Free, auto-renewing.
# ------------------------------------------------------------------

# The zone is OWNED by infra/bootstrap; here it is only looked up.
data "aws_route53_zone" "main" {
  name         = var.domain
  private_zone = false
}

resource "aws_acm_certificate" "app" {
  domain_name               = var.domain
  subject_alternative_names = ["*.${var.domain}"]
  validation_method         = "DNS"

  lifecycle {
    create_before_destroy = true # a replacement is issued before the old one is removed
  }
}

# ACM asks us to publish a CNAME to prove we own the domain.
# The apex and the wildcard share the SAME record, hence allow_overwrite.
resource "aws_route53_record" "validation" {
  for_each = {
    for o in aws_acm_certificate.app.domain_validation_options : o.domain_name => o
  }

  zone_id         = data.aws_route53_zone.main.zone_id
  name            = each.value.resource_record_name
  type            = each.value.resource_record_type
  records         = [each.value.resource_record_value]
  ttl             = 60
  allow_overwrite = true
}

# Waits until ACM has seen the records and issued the certificate.
resource "aws_acm_certificate_validation" "app" {
  certificate_arn         = aws_acm_certificate.app.arn
  validation_record_fqdns = [for r in aws_route53_record.validation : r.fqdn]
}
