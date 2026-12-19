# ------------------------------------------------------------------
# main.tf: layer 1 for the dev environment. Calls the modules in order:
#   network -> eks, and dns (independent: only needs the hosted zone)
# ------------------------------------------------------------------
module "network" {
  source = "../../modules/network"

  name     = var.cluster_name
  vpc_cidr = var.vpc_cidr
}

module "eks" {
  source = "../../modules/eks"

  cluster_name       = var.cluster_name
  kubernetes_version = var.kubernetes_version
  admin_cidrs        = var.admin_cidrs

  # Outputs of one module become inputs of the next: this is also what
  # tells Terraform to build the network BEFORE the cluster.
  vpc_id     = module.network.vpc_id
  subnet_ids = module.network.private_subnet_ids
}

module "dns" {
  source = "../../modules/dns"

  domain = var.domain
}
