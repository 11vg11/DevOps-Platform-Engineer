# ------------------------------------------------------------------
# main.tf: the VPC for the EKS cluster (wraps terraform-aws-modules/vpc).
#
# 2 AZs, each with one private subnet (nodes + pods) and one public
# subnet (ALB, NAT). Subnet ranges are derived from var.vpc_cidr, so
# changing the VPC range moves every subnet with it.
# ------------------------------------------------------------------

# Read the list of AZs available in the region
data "aws_availability_zones" "available" {
  state = "available"
}

locals {
  az_count = 2 # minimum for EKS and the ALB
  azs      = slice(data.aws_availability_zones.available.names, 0, local.az_count)

  # cidrsubnet(range, extra_bits, index): split var.vpc_cidr into smaller blocks
  #   /16 + 3 bits = /19 (8,192 IPs): 10.0.0.0/19, 10.0.32.0/19   -> pods need many IPs
  #   /16 + 8 bits = /24 (256 IPs):   10.0.64.0/24, 10.0.65.0/24  -> only ALB and NAT
  private_subnets = [for i in range(local.az_count) : cidrsubnet(var.vpc_cidr, 3, i)]
  public_subnets  = [for i in range(local.az_count) : cidrsubnet(var.vpc_cidr, 8, 64 + i)]
}

module "vpc" {
  source  = "terraform-aws-modules/vpc/aws"
  version = "~> 6.9"

  name = "${var.name}-vpc"
  cidr = var.vpc_cidr
  azs  = local.azs

  private_subnets = local.private_subnets
  public_subnets  = local.public_subnets

  enable_nat_gateway = true # nodes in private subnets need outbound internet (pull images)
  single_nat_gateway = true # one NAT for both AZs: saves ~$1.10/day, not HA (documented limitation)

  # VPC Flow Logs: a record of REJECTED connections (port scans, blocked
  # traffic) for security investigations. REJECT only and 7 days keep the
  # CloudWatch cost to cents; ALL would log every packet flow.
  enable_flow_log                                 = true
  flow_log_traffic_type                           = "REJECT"
  flow_log_destination_type                       = "cloud-watch-logs"
  create_flow_log_cloudwatch_log_group            = true
  create_flow_log_cloudwatch_iam_role             = true
  flow_log_cloudwatch_log_group_retention_in_days = 7

  # Tags the AWS Load Balancer Controller uses to find subnets
  public_subnet_tags  = { "kubernetes.io/role/elb" = 1 }
  private_subnet_tags = { "kubernetes.io/role/internal-elb" = 1 }
}
