# infra: AWS foundation and the EKS cluster

Everything outside Kubernetes. Two Terraform roots with different lifetimes:

| Root | Creates | Lifetime |
| --- | --- | --- |
| [`terraform/bootstrap`](terraform/bootstrap) | S3 state bucket, Route 53 hosted zone, monthly budget | Created once; destroyed only when the project ends |
| [`terraform/cluster`](terraform/cluster) | VPC, EKS (Terraform EKS module), 2 × Spot nodes, Pod Identity roles, ACM certificate | Rebuilt on demand; destroyed when not in use |

Covers assignment task **1 (EKS infrastructure)** and the AWS side of task **5 (public access)**.

## Status

| Component | Implemented | Verified |
| --- | --- | --- |
| Remote state (S3, versioned, encrypted, native locking) | 🔨 | — |
| Route 53 hosted zone + GoDaddy delegation | ⏳ | — |
| Budget alert | ⏳ | — |
| VPC: 2 AZs, private + public subnets, 1 NAT | ⏳ | — |
| EKS + managed node group, 2 × Spot | ⏳ | — |
| Pod Identity: LB Controller, ExternalDNS | ⏳ | — |
| ACM certificate (DNS validation) | ⏳ | — |

## Layout

```text
infra/terraform/
+-- bootstrap/
|   +-- terraform.tf              Required Terraform and provider versions
|   +-- providers.tf              AWS connection and default tags
|   +-- state.tf                  S3 bucket for remote state (versioning, encryption, private)
|   +-- dns.tf                    Route 53 hosted zone (its nameservers go to GoDaddy)
|   +-- budget.tf                 Monthly cost budget with email alerts
|   +-- variables.tf              Inputs
|   +-- outputs.tf                Bucket name, zone ID, nameservers
|   +-- terraform.tfvars.example  Example inputs (terraform.tfvars is git-ignored)
+-- cluster/
    +-- terraform.tf              Required versions
    +-- backend.tf                S3 backend (bucket from ../../../backend.hcl)
    +-- providers.tf              AWS connection and default tags
    +-- vpc.tf                    terraform-aws-modules/vpc
    +-- eks.tf                    terraform-aws-modules/eks: cluster, addons, Spot node group
    +-- iam.tf                    Pod Identity roles for in-cluster controllers
    +-- acm.tf                    TLS certificate + validation records
    +-- variables.tf              Inputs
    +-- outputs.tf                Values read by platform/ and app/
    +-- terraform.tfvars.example  Example inputs
```
