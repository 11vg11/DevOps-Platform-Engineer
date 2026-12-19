# ------------------------------------------------------------------
# main.tf: layer 1 for the dev environment. Calls the modules in order:
#   network -> eks -> dns (eks and dns are added in the next steps)
# ------------------------------------------------------------------
module "network" {
  source = "../../modules/network"

  name     = var.cluster_name
  vpc_cidr = var.vpc_cidr
}
