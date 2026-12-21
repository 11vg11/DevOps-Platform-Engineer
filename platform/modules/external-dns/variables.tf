# ------------------------------------------------------------------
# variables.tf: inputs of the ExternalDNS module.
# ------------------------------------------------------------------
variable "cluster_name" {
  description = "EKS cluster name (also the TXT owner ID that marks records as ours)."
  type        = string
}

variable "region" {
  description = "AWS region."
  type        = string
}

variable "domain" {
  description = "Only records under this domain are managed."
  type        = string
}

variable "zone_arn" {
  description = "Hosted zone ExternalDNS may change (least privilege: this zone only)."
  type        = string
}

variable "chart_version" {
  description = "Pinned version of the external-dns Helm chart."
  type        = string
}
