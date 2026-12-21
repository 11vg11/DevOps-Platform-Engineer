# ------------------------------------------------------------------
# dns.tf: the public hosted zone for the project domain.
# GoDaddy stays the registrar; Route 53 answers DNS queries, so Terraform
# can manage every record (ACM validation, app record, health check).
#
# Lives in bootstrap on purpose: a recreated zone gets 4 NEW nameservers,
# and GoDaddy would have to be updated (and DNS re-propagated) every time.
# ------------------------------------------------------------------
resource "aws_route53_zone" "main" {
  name    = var.domain
  comment = "Managed by Terraform (eks-platform/bootstrap)"
}
