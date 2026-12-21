# ------------------------------------------------------------------
# variables.tf: the inputs of the DNS module.
# ------------------------------------------------------------------
variable "domain" {
  description = "Apex domain; its hosted zone already exists (created by infra/bootstrap)."
  type        = string
}
