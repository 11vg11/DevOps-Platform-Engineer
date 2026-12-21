# Final Roadmap: EKS Platform Assignment (DevOps / Platform Engineer)

> This is the **build guide**. For every step it says **what** to build, **how** to build it (commands and code), **why** it's done that way, and **how to check it works**. Work top to bottom. Each step ends with a commit.
>
> **Deadline:** 1 week from receiving the task · **Delivery:** a public Git repo · **Graded on:** Terraform/IaC · AWS/EKS · Kubernetes · Monitoring & Alerting · Security · Git structure · Documentation · Engineering decisions.
>
> **Status (2026-12-17):** only `README.md`, `ROADMAP.md` and the task PDF exist. No code, no git repo yet. The README Gantt chart started on 2026-12-16, so you are about **1 day behind**: do Day 0 + Day 1 today, and **change the GoDaddy nameservers first** (DNS can take up to 48h).

---

## Table of contents
- [0. Golden rules](#0-golden-rules)
- [1. Final technical decisions](#1-final-technical-decisions)
- [2. Changes vs. the first plan (update the README too)](#2-changes-vs-the-first-plan-update-the-readme-too)
- [3. Final repository layout](#3-final-repository-layout)
- [4. Day 0: tools, accounts, repo skeleton](#4-day-0-tools-accounts-repo-skeleton)
- [5. Day 1: bootstrap + VPC + EKS on Spot (Task 1)](#5-day-1-bootstrap--vpc--eks-on-spot-task-1)
- [6. Day 2: platform stack, LB Controller, app via helm_release (Task 2)](#6-day-2-platform-stack-lb-controller-app-via-helm_release-task-2)
- [7. Day 3: domain, TLS, external health check (Task 5)](#7-day-3-domain-tls-external-health-check-task-5)
- [8. Day 4: monitoring + logging + dashboard (Task 3)](#8-day-4-monitoring--logging--dashboard-task-3)
- [9. Day 5: alerting to Slack (Task 4)](#9-day-5-alerting-to-slack-task-4)
- [10. Day 6: load testing (Task 6)](#10-day-6-load-testing-task-6)
- [11. Day 7: documentation, CI, polish, cleanup (Task 7)](#11-day-7-documentation-ci-polish-cleanup-task-7)
- [12. Requirement → deliverable checklist](#12-requirement--deliverable-checklist)
- [13. Cost](#13-cost)
- [14. Troubleshooting: the common traps](#14-troubleshooting-the-common-traps)
- [15. If you run out of time](#15-if-you-run-out-of-time)

---

## 0. Golden rules

1. **Nothing secret goes into Git.** Webhooks, passwords, account IDs in backend config, emails: all in git-ignored files (`*.tfvars`, `backend.hcl`, `.env`) or `TF_VAR_*` env vars. Only `*.example` files are committed. `gitleaks` checks every commit.
2. **Everything is Terraform.** No clicking in the console except: GoDaddy nameservers, the Slack webhook, confirming the SNS email. Write those down in the README as "manual steps".
3. **Pin every version**: Terraform, providers, modules, Helm charts. Reviewers check this. Use `helm search repo <chart> --versions` and the Terraform Registry to get current versions, then pin exact chart versions and `~>` for modules.
4. **One small commit per step**, with a clear message (`feat(infra): add spot node group`). Better still: one branch + PR per day, merged into `main`. This shows "Git structure".
5. **Destroy when you stop working** (~$5–6/day). `bootstrap` stays alive until the very end.
6. **Write down every decision as you go** (a `docs/decisions.md` scratch file). On Day 7 it becomes the "Engineering decisions" section. That's a graded item.

---

## 1. Final technical decisions

| Area | Decision | Why (say this in the README) |
|---|---|---|
| Region | `eu-central-1` | Close, good Spot capacity |
| Terraform | `>= 1.10`, AWS provider `~> 6.0`, Helm provider `~> 3.0`, Kubernetes provider `~> 2.x` | `use_lockfile` = native S3 locking, so no DynamoDB table |
| Stacks | `bootstrap` → `01-infra` → `02-platform` | The Helm/Kubernetes providers need a cluster that already exists. Separate stacks make `plan`/`destroy` reliable |
| Backend config | Partial config: `backend.hcl` (git-ignored) holds the bucket name | The bucket name contains the account ID. Keeps it out of the public repo |
| VPC | `terraform-aws-modules/vpc/aws ~> 6.0`, 2 AZs, private + public subnets, **one NAT** | Nodes stay private. One NAT saves ~$1.2/day (documented as not HA) |
| EKS | `terraform-aws-modules/eks/aws ~> 21.0` (the task asks for the EKS module) | Community standard. v21 uses the new variable names (`name`, `kubernetes_version`, `addons`) |
| Nodes | 1 managed node group, `capacity_type = "SPOT"`, `["t3a.medium","t3.medium"]`, min/desired/max = 2 | 2 vCPU / 4 GiB is the smallest size that fits app + Prometheus + Loki + Grafana. `*.small` (2 GiB, 11 pods max) does not. Two instance types → better Spot availability |
| AMI | `AL2023_x86_64_STANDARD` | AL2 is end-of-life for EKS |
| Pod → AWS IAM | **EKS Pod Identity** (addon `eks-pod-identity-agent` + `terraform-aws-modules/eks-pod-identity/aws`) | AWS's current recommendation. Simpler than IRSA (no OIDC trust policy to write) |
| Ingress | AWS Load Balancer Controller → **ALB**, `target-type: ip` | Required. `ip` mode sends traffic straight to pod IPs |
| DNS record | **ExternalDNS** creates `app.projectomega.shop → ALB` | The ALB is made by the controller, not Terraform, so Terraform doesn't know its name at plan time. ExternalDNS also deletes the record on destroy |
| TLS | ACM certificate with DNS validation (Terraform) | Free, auto-renewing |
| App | **podinfo** (Helm chart `stefanprodan/podinfo`) | Has `/metrics` (Prometheus histogram), `/healthz`, `/readyz`, JSON logs |
| Metrics | `kube-prometheus-stack` with Alertmanager **disabled** | Prometheus + Grafana + node-exporter + kube-state-metrics in one chart. Grafana does the alerting |
| Logs | **Loki** (single binary, filesystem) + **Grafana Alloy** (1-replica Deployment, `loki.source.kubernetes`) | Promtail is deprecated. Alloy tails logs through the API; one replica means no duplicate logs and no hostPath mounts |
| Alerting | Grafana unified alerting, provisioned as code, contact point **Slack** | Required. The webhook URL lives in a K8s Secret and reaches Grafana as an env var |
| Health check | **Route 53 health check** (HTTPS `/healthz`, 3 regions) → CloudWatch alarm (**us-east-1**) → SNS email | External to the cluster, so it still fires when the whole cluster is down |
| Load test | **k6** from outside the cluster, 2 scenarios (ramping VUs + ramping arrival rate) | Scriptable; built-in HTML report |
| Quality | pre-commit (`terraform fmt/validate`, `tflint`, `gitleaks`) + GitHub Actions running the same checks | Shows security and IaC discipline without any AWS credentials in CI |

---

## 2. Changes vs. the first plan (update the README too)

The first README has a few things that won't work as written. Fix them on Day 7 (or now):

| In the current README | Problem | Final version |
|---|---|---|
| `curl …/stress/cpu` to test alerts | **podinfo has no `/stress/cpu` endpoint.** Stress is a startup flag, not an HTTP route | Use the k6 test, or a temporary `stress` pod in the `app` namespace (see Day 5) |
| IRSA for the LB Controller | Works, but it's the older pattern | Pod Identity (or keep IRSA and explain why: both are fine, just be consistent) |
| Alloy as a DaemonSet | With `loki.source.kubernetes` every DaemonSet pod would tail *all* pods → duplicate logs | Alloy as a 1-replica Deployment (explain the trade-off) |
| Route 53 record for the ALB made by Terraform in 01-infra | The ALB doesn't exist when 01-infra runs | ExternalDNS in 02-platform |
| Health check in 01-infra | It would fire "down" for days before the app exists | Health check + alarm in 02-platform |
| Route 53 health-check alarm in the cluster region | Route 53 health-check metrics exist **only in us-east-1** | CloudWatch alarm + SNS topic use an `aws.use1` provider alias |

---

## 3. Final repository layout

```
.
├── README.md
├── ROADMAP.md
├── Makefile                          ← make bootstrap / infra / platform / destroy
├── .gitignore
├── .pre-commit-config.yaml
├── .tflint.hcl
├── .github/workflows/ci.yml          ← fmt, validate, tflint, gitleaks (no AWS creds)
│
├── terraform/
│   ├── backend.hcl.example           ← bucket = "…" (real backend.hcl is git-ignored)
│   ├── bootstrap/                    ← S3 state bucket, Route 53 zone, budget alarm
│   │   ├── versions.tf  main.tf  variables.tf  outputs.tf
│   ├── 01-infra/                     ← VPC, EKS, Spot nodes, Pod Identity roles, ACM
│   │   ├── versions.tf  backend.tf  providers.tf
│   │   ├── vpc.tf  eks.tf  iam.tf  acm.tf
│   │   ├── variables.tf  outputs.tf  terraform.tfvars.example
│   └── 02-platform/                  ← everything inside Kubernetes + health check
│       ├── versions.tf  backend.tf  providers.tf  data.tf
│       ├── lb-controller.tf  external-dns.tf
│       ├── monitoring.tf  logging.tf  app.tf
│       ├── alerting.tf  healthcheck.tf  secrets.tf
│       ├── variables.tf  outputs.tf  terraform.tfvars.example
│
├── helm-values/
│   ├── aws-load-balancer-controller.yaml
│   ├── external-dns.yaml
│   ├── kube-prometheus-stack.yaml
│   ├── loki.yaml
│   ├── alloy.yaml
│   └── podinfo.yaml
├── dashboards/podinfo-overview.json
├── alerting/
│   ├── contact-points.yaml
│   ├── policies.yaml
│   └── rules.yaml
├── load-test/
│   ├── k6-ramping-vus.js
│   ├── k6-arrival-rate.js
│   └── results/                      ← summary.json, report.html
└── docs/
    ├── decisions.md
    ├── load-test-report.md
    └── screenshots/
```

---

## 4. Day 0: tools, accounts, repo skeleton

### 4.1 Install the tools (macOS)
```bash
brew install terraform awscli kubectl helm k6 tflint pre-commit gitleaks jq
brew install hashicorp/tap/terraform   # if the core formula is too old (need >= 1.10)
terraform version && aws --version && kubectl version --client && helm version && k6 version
```

### 4.2 AWS access
- **What:** an IAM user or SSO role with admin rights, used through a named profile.
- **How:** `aws configure sso` (preferred) or `aws configure --profile eks-assignment`, then `export AWS_PROFILE=eks-assignment`.
- **Check:** `aws sts get-caller-identity` shows the right account.
- **Never** use the root account's keys.

### 4.3 Slack
1. Create a workspace (or use one you have) and a channel `#alerts`.
2. api.slack.com/apps → **Create App** → *From scratch* → **Incoming Webhooks** → On → **Add New Webhook** → pick `#alerts`.
3. Copy the URL **into your password manager only**. It will be `TF_VAR_slack_webhook_url`.

### 4.4 Repo skeleton
```bash
cd "<project folder>"
git init -b main
```

`.gitignore`:
```gitignore
# Terraform
**/.terraform/*
*.tfstate
*.tfstate.*
crash.log
*.tfvars
!*.tfvars.example
backend.hcl
.terraform.tfstate.lock.info
# Secrets / local
.env
*.pem
kubeconfig*
# Load test raw output (keep summaries)
load-test/results/*.raw.*
.DS_Store
```
> Keep `.terraform.lock.hcl` **committed**: it pins provider versions.

`.pre-commit-config.yaml`:
```yaml
repos:
  - repo: https://github.com/antonbabenko/pre-commit-terraform
    rev: v1.96.0            # pin to the latest tag
    hooks:
      - id: terraform_fmt
      - id: terraform_validate
        args: ["--hook-config=--retry-once-with-cleanup=true", "--tf-init-args=-backend=false"]
      - id: terraform_tflint
  - repo: https://github.com/gitleaks/gitleaks
    rev: v8.21.0            # pin to the latest tag
    hooks:
      - id: gitleaks
  - repo: https://github.com/pre-commit/pre-commit-hooks
    rev: v5.0.0
    hooks:
      - id: detect-private-key
      - id: end-of-file-fixer
      - id: trailing-whitespace
```
```bash
pre-commit install
git add . && git commit -m "chore: repo skeleton, gitignore, pre-commit"
gh repo create <name> --public --source . --push     # or create it on github.com
```
**Check:** `git status` shows no `.tfvars`/`backend.hcl`. Commit a fake secret on a throwaway branch and confirm gitleaks blocks it.

---

## 5. Day 1: bootstrap + VPC + EKS on Spot (Task 1)

### 5.1 `terraform/bootstrap`: state bucket, DNS zone, budget

**What:** the long-lived things: the S3 bucket for remote state, the Route 53 hosted zone, and a budget alert.
**Why separate:** if the hosted zone were destroyed and recreated with the cluster, Route 53 would give it **new nameservers** and you would have to edit GoDaddy again every time.

`versions.tf`:
```hcl
terraform {
  required_version = ">= 1.10"
  required_providers {
    aws = { source = "hashicorp/aws", version = "~> 6.0" }
  }
}

provider "aws" {
  region = var.region
  default_tags {
    tags = { Project = "eks-platform", ManagedBy = "terraform", Stack = "bootstrap" }
  }
}
```

`main.tf`:
```hcl
data "aws_caller_identity" "current" {}

resource "aws_s3_bucket" "tfstate" {
  bucket = "tfstate-eks-platform-${data.aws_caller_identity.current.account_id}"
  lifecycle { prevent_destroy = false } # set true if you want extra safety
}

resource "aws_s3_bucket_versioning" "tfstate" {
  bucket = aws_s3_bucket.tfstate.id
  versioning_configuration { status = "Enabled" }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "tfstate" {
  bucket = aws_s3_bucket.tfstate.id
  rule {
    apply_server_side_encryption_by_default { sse_algorithm = "AES256" }
  }
}

resource "aws_s3_bucket_public_access_block" "tfstate" {
  bucket                  = aws_s3_bucket.tfstate.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_route53_zone" "main" {
  name = var.domain # "projectomega.shop"
}

resource "aws_budgets_budget" "monthly" {
  name         = "eks-assignment"
  budget_type  = "COST"
  limit_amount = "30"
  limit_unit   = "USD"
  time_unit    = "MONTHLY"
  notification {
    comparison_operator        = "GREATER_THAN"
    threshold                  = 80
    threshold_type             = "PERCENTAGE"
    notification_type          = "ACTUAL"
    subscriber_email_addresses = [var.budget_email]
  }
}
```

`outputs.tf`: `state_bucket`, `zone_id`, `name_servers = aws_route53_zone.main.name_servers`.

**Run it:**
```bash
cd terraform/bootstrap
terraform init && terraform apply
terraform output name_servers
```

**Its own state:** bootstrap starts with **local** state (the bucket doesn't exist yet). Once applied, move it into the bucket:
```hcl
# add to versions.tf
terraform {
  backend "s3" {
    key          = "bootstrap/terraform.tfstate"
    region       = "eu-central-1"
    use_lockfile = true
    encrypt      = true
  }
}
```
```bash
cp ../backend.hcl.example ../backend.hcl   # put the real bucket name in it
terraform init -backend-config=../backend.hcl -migrate-state
```
`backend.hcl.example`:
```hcl
bucket = "tfstate-eks-platform-<ACCOUNT_ID>"
```

### 5.2 ⚠️ GoDaddy → Route 53 (do it now)
1. GoDaddy → **My Products** → `projectomega.shop` → **DNS** → **Nameservers** → **Change** → *I'll use my own nameservers*.
2. Paste the 4 `awsdns` nameservers → Save.
3. Check it (repeat later, it can take hours):
   ```bash
   dig NS projectomega.shop +short
   dig NS projectomega.shop @8.8.8.8 +short
   ```
**Done when:** both commands list the `awsdns-…` servers.

### 5.3 `terraform/01-infra`: VPC

`backend.tf`:
```hcl
terraform {
  backend "s3" {
    key          = "01-infra/terraform.tfstate"
    region       = "eu-central-1"
    use_lockfile = true
    encrypt      = true
  }
}
```

`vpc.tf`:
```hcl
data "aws_availability_zones" "available" { state = "available" }

locals {
  name = "eks-platform"
  azs  = slice(data.aws_availability_zones.available.names, 0, 2)
}

module "vpc" {
  source  = "terraform-aws-modules/vpc/aws"
  version = "~> 6.0"

  name = local.name
  cidr = "10.0.0.0/16"
  azs  = local.azs

  private_subnets = ["10.0.0.0/19", "10.0.32.0/19"]   # big: every pod gets a VPC IP
  public_subnets  = ["10.0.64.0/24", "10.0.65.0/24"]

  enable_nat_gateway = true
  single_nat_gateway = true   # cost; documented as a limitation

  # The LB Controller uses these tags to find where to put the ALB
  public_subnet_tags  = { "kubernetes.io/role/elb" = 1 }
  private_subnet_tags = { "kubernetes.io/role/internal-elb" = 1 }
}
```
**Why /19 private subnets:** the VPC CNI gives every pod a real VPC IP address, so small subnets run out of IPs fast.

### 5.4 `01-infra`: EKS + Spot node group

`eks.tf`:
```hcl
module "eks" {
  source  = "terraform-aws-modules/eks/aws"
  version = "~> 21.0"

  name               = local.name
  kubernetes_version = var.kubernetes_version   # newest version in *standard* support (check: aws eks describe-cluster-versions)

  endpoint_public_access       = true
  endpoint_public_access_cidrs = var.admin_cidrs  # your IP /32, not 0.0.0.0/0
  enable_cluster_creator_admin_permissions = true # gives your IAM identity cluster-admin via access entries

  vpc_id     = module.vpc.vpc_id
  subnet_ids = module.vpc.private_subnets

  addons = {
    vpc-cni                = { before_compute = true }
    eks-pod-identity-agent = { before_compute = true }
    kube-proxy             = {}
    coredns                = {}
  }

  eks_managed_node_groups = {
    spot = {
      ami_type       = "AL2023_x86_64_STANDARD"
      instance_types = ["t3a.medium", "t3.medium"]
      capacity_type  = "SPOT"

      min_size     = 2
      max_size     = 2
      desired_size = 2

      labels = { workload = "general" }
    }
  }
}
```
> The variable names above are for **module v21**. If you pin v20, they are `cluster_name`, `cluster_version`, `cluster_addons`, `cluster_endpoint_public_access`. Check the module's README for the version you pin.

**Why these instance types:** on `t3a.medium` the VPC CNI allows **17 pods per node** (34 in total). This setup needs about 22–25 (kube-system ~10, monitoring ~8, app 2, ExternalDNS 1, LBC 2). If you hit the limit, turn on prefix delegation (`vpc-cni` addon config `ENABLE_PREFIX_DELEGATION=true`).

### 5.5 `01-infra`: IAM for controllers (Pod Identity)

`iam.tf`:
```hcl
module "lbc_pod_identity" {
  source  = "terraform-aws-modules/eks-pod-identity/aws"
  version = "~> 2.0"   # check the registry for the release that supports AWS provider v6

  name                            = "aws-load-balancer-controller"
  attach_aws_lb_controller_policy = true

  associations = {
    this = {
      cluster_name    = module.eks.cluster_name
      namespace       = "kube-system"
      service_account = "aws-load-balancer-controller"
    }
  }
}

module "external_dns_pod_identity" {
  source  = "terraform-aws-modules/eks-pod-identity/aws"
  version = "~> 2.0"

  name                          = "external-dns"
  attach_external_dns_policy    = true
  external_dns_hosted_zone_arns = [data.aws_route53_zone.main.arn]   # only this zone: least privilege

  associations = {
    this = {
      cluster_name    = module.eks.cluster_name
      namespace       = "external-dns"
      service_account = "external-dns"
    }
  }
}
```

### 5.6 `01-infra`: ACM certificate

`acm.tf`:
```hcl
data "aws_route53_zone" "main" { name = var.domain }

resource "aws_acm_certificate" "app" {
  domain_name               = var.domain
  subject_alternative_names = ["*.${var.domain}"]
  validation_method         = "DNS"
  lifecycle { create_before_destroy = true }
}

resource "aws_route53_record" "acm_validation" {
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

resource "aws_acm_certificate_validation" "app" {
  certificate_arn         = aws_acm_certificate.app.arn
  validation_record_fqdns = [for r in aws_route53_record.acm_validation : r.fqdn]
}
```
> The apex and the wildcard share one validation record, so `allow_overwrite` avoids a duplicate-record error.
> Validation **only finishes after the GoDaddy delegation works**. If `apply` hangs here, check `dig NS` again.

`outputs.tf`: `region`, `cluster_name`, `cluster_endpoint`, `cluster_certificate_authority_data`, `vpc_id`, `acm_certificate_arn`, `zone_id`, `domain`.

### 5.7 Apply and verify
```bash
cd terraform/01-infra
cp terraform.tfvars.example terraform.tfvars   # region, domain, admin_cidrs = ["<your-ip>/32"], kubernetes_version
terraform init -backend-config=../backend.hcl
terraform plan -out tfplan && terraform apply tfplan     # ~15 min
aws eks update-kubeconfig --name eks-platform --region eu-central-1
kubectl get nodes -L eks.amazonaws.com/capacityType,node.kubernetes.io/instance-type
kubectl get pods -A
```
**Done when:** 2 nodes are `Ready` with `capacityType=SPOT`, and the `coredns`/`aws-node`/`kube-proxy`/`eks-pod-identity-agent` pods are Running.
📸 Screenshot `kubectl get nodes` → `docs/screenshots/01-nodes-spot.png`.
**Commits:** `feat(bootstrap): state bucket, hosted zone, budget` · `feat(infra): vpc` · `feat(infra): eks with spot node group` · `feat(infra): pod identity roles and acm certificate`.

---

## 6. Day 2: platform stack, LB Controller, app via helm_release (Task 2)

### 6.1 Providers that read the cluster from 01-infra

`data.tf`:
```hcl
data "terraform_remote_state" "infra" {
  backend = "s3"
  config = {
    bucket = var.state_bucket
    key    = "01-infra/terraform.tfstate"
    region = var.region
  }
}

locals {
  infra = data.terraform_remote_state.infra.outputs
}
```

`providers.tf` (Helm provider **v3** syntax: `kubernetes = { … }` is an attribute, not a block):
```hcl
provider "aws" {
  region = local.infra.region
}

provider "aws" {             # Route 53 health-check metrics only exist in us-east-1
  alias  = "use1"
  region = "us-east-1"
}

provider "kubernetes" {
  host                   = local.infra.cluster_endpoint
  cluster_ca_certificate = base64decode(local.infra.cluster_certificate_authority_data)
  exec {
    api_version = "client.authentication.k8s.io/v1beta1"
    command     = "aws"
    args        = ["eks", "get-token", "--cluster-name", local.infra.cluster_name, "--region", local.infra.region]
  }
}

provider "helm" {
  kubernetes = {
    host                   = local.infra.cluster_endpoint
    cluster_ca_certificate = base64decode(local.infra.cluster_certificate_authority_data)
    exec = {
      api_version = "client.authentication.k8s.io/v1beta1"
      command     = "aws"
      args        = ["eks", "get-token", "--cluster-name", local.infra.cluster_name, "--region", local.infra.region]
    }
  }
}
```
**Why `exec`:** a token from `aws_eks_cluster_auth` expires after 15 minutes and long applies fail with `Unauthorized`. `exec` fetches a fresh token each time.

### 6.2 AWS Load Balancer Controller

`lb-controller.tf`:
```hcl
resource "helm_release" "lbc" {
  name       = "aws-load-balancer-controller"
  repository = "https://aws.github.io/eks-charts"
  chart      = "aws-load-balancer-controller"
  version    = var.chart_versions.lbc          # pin
  namespace  = "kube-system"

  values = [templatefile("${path.module}/../../helm-values/aws-load-balancer-controller.yaml", {
    cluster_name = local.infra.cluster_name
    region       = local.infra.region
    vpc_id       = local.infra.vpc_id
  })]
}
```
`helm-values/aws-load-balancer-controller.yaml`:
```yaml
clusterName: ${cluster_name}
region: ${region}
vpcId: ${vpc_id}
serviceAccount:
  create: true
  name: aws-load-balancer-controller   # must match the Pod Identity association
```
**Check:** `kubectl -n kube-system logs deploy/aws-load-balancer-controller | head` shows no `AccessDenied`.

### 6.3 ExternalDNS

`external-dns.tf`: `helm_release` from `https://kubernetes-sigs.github.io/external-dns/`, chart `external-dns`, namespace `external-dns`, `create_namespace = true`.
`helm-values/external-dns.yaml`:
```yaml
provider:
  name: aws
env:
  - name: AWS_DEFAULT_REGION
    value: eu-central-1
serviceAccount:
  name: external-dns
domainFilters: ["projectomega.shop"]
sources: ["ingress"]
policy: sync                 # also deletes records it created
registry: txt
txtOwnerId: eks-platform     # marks records as "owned by this cluster"
```

### 6.4 podinfo via `helm_release`

`app.tf`:
```hcl
resource "helm_release" "podinfo" {
  name             = "podinfo"
  repository       = "https://stefanprodan.github.io/podinfo"
  chart            = "podinfo"
  version          = var.chart_versions.podinfo
  namespace        = "app"
  create_namespace = true

  values = [templatefile("${path.module}/../../helm-values/podinfo.yaml", {
    host     = "app.${local.infra.domain}"
    cert_arn = local.infra.acm_certificate_arn
  })]

  # The order matters for apply AND destroy:
  # - the LBC webhook must exist before the Ingress is created
  # - the ServiceMonitor CRD comes from kube-prometheus-stack
  # - on destroy, podinfo (the Ingress) is removed FIRST, while the LBC and
  #   ExternalDNS are still running, so they delete the ALB and the DNS record
  depends_on = [helm_release.lbc, helm_release.external_dns, helm_release.kube_prometheus_stack]
}
```
> On Day 2 there's no `kube_prometheus_stack` yet: leave that dependency and `serviceMonitor` out for now and add them on Day 4.

`helm-values/podinfo.yaml`:
```yaml
replicaCount: 2

resources:                # "default configuration" the load test will measure
  requests: { cpu: 100m, memory: 64Mi }
  limits:   { cpu: 200m, memory: 128Mi }

# Spread the 2 replicas over the 2 nodes so a Spot interruption doesn't take both
affinity:
  podAntiAffinity:
    preferredDuringSchedulingIgnoredDuringExecution:
      - weight: 100
        podAffinityTerm:
          topologyKey: kubernetes.io/hostname
          labelSelector:
            matchLabels: { app.kubernetes.io/name: podinfo }

serviceMonitor:
  enabled: false          # true from Day 4
  interval: 15s

ingress:
  enabled: true
  className: alb
  annotations:
    alb.ingress.kubernetes.io/scheme: internet-facing
    alb.ingress.kubernetes.io/target-type: ip
    alb.ingress.kubernetes.io/healthcheck-path: /readyz
    alb.ingress.kubernetes.io/listen-ports: '[{"HTTP":80},{"HTTPS":443}]'
    alb.ingress.kubernetes.io/ssl-redirect: "443"
    alb.ingress.kubernetes.io/certificate-arn: ${cert_arn}
    alb.ingress.kubernetes.io/ssl-policy: ELBSecurityPolicy-TLS13-1-2-2021-06
  hosts:
    - host: ${host}
      paths:
        - path: /
          pathType: Prefix
```
> Check the key names against the pinned chart version: `helm show values podinfo/podinfo --version <v>`. Add a `PodDisruptionBudget` (minAvailable: 1) if the chart supports it, or as a `kubernetes_manifest`.

### 6.5 Apply and verify
```bash
cd terraform/02-platform
terraform init -backend-config=../backend.hcl
terraform apply
kubectl -n app get pods,svc,ingress
kubectl -n external-dns logs deploy/external-dns | grep -i "app.projectomega"
curl -sI http://$(kubectl -n app get ingress podinfo -o jsonpath='{.status.loadBalancer.ingress[0].hostname}')
```
**Done when:** the ALB answers, the targets are healthy (EC2 → Target groups), and ExternalDNS logs show the record being created.
**Commits:** `feat(platform): providers and remote state` · `feat(platform): aws load balancer controller` · `feat(platform): external-dns` · `feat(app): podinfo via helm_release with alb ingress`.

---

## 7. Day 3: domain, TLS, external health check (Task 5)

### 7.1 Verify HTTPS end to end
```bash
dig app.projectomega.shop +short                          # ALB IPs
curl -sI http://app.projectomega.shop    | head -3          # 301 → https
curl -s  https://app.projectomega.shop/healthz             # {"status":"OK"}
curl -s  https://app.projectomega.shop/api/info | jq
echo | openssl s_client -connect app.projectomega.shop:443 -servername app.projectomega.shop 2>/dev/null | openssl x509 -noout -issuer -dates
```

### 7.2 Route 53 health check + alarm

`healthcheck.tf`:
```hcl
resource "aws_route53_health_check" "app" {
  fqdn              = "app.${local.infra.domain}"
  port              = 443
  type              = "HTTPS"
  resource_path     = "/healthz"
  request_interval  = 30
  failure_threshold = 3
  enable_sni        = true
  measure_latency   = true
  regions           = ["us-east-1", "eu-west-1", "ap-southeast-1"]   # checked from 3 continents
  tags              = { Name = "app-projectomega-healthz" }

  depends_on = [helm_release.podinfo]
}

resource "aws_sns_topic" "health" {
  provider = aws.use1
  name     = "app-health-alerts"
}

resource "aws_sns_topic_subscription" "email" {
  provider  = aws.use1
  topic_arn = aws_sns_topic.health.arn
  protocol  = "email"
  endpoint  = var.alert_email          # from tfvars (git-ignored); confirm the email AWS sends
}

resource "aws_cloudwatch_metric_alarm" "app_down" {
  provider            = aws.use1
  alarm_name          = "app-projectomega-down"
  namespace           = "AWS/Route53"
  metric_name         = "HealthCheckStatus"
  dimensions          = { HealthCheckId = aws_route53_health_check.app.id }
  statistic           = "Minimum"
  period              = 60
  evaluation_periods  = 2
  comparison_operator = "LessThanThreshold"
  threshold           = 1
  treat_missing_data  = "breaching"
  alarm_actions       = [aws_sns_topic.health.arn]
  ok_actions          = [aws_sns_topic.health.arn]
}
```
> **Optional, to Slack:** subscribe the SNS topic to Slack through *Amazon Q Developer in chat applications* (formerly AWS Chatbot). It needs a one-time Slack authorization in the console; document it as a manual step.

### 7.3 Test it
```bash
kubectl -n app scale deploy podinfo --replicas=0     # simulate an outage
# wait ~2–3 min → health check Unhealthy → alarm → email
kubectl -n app scale deploy podinfo --replicas=2     # → OK email
```
**Done when:** the health check shows *Healthy* in all regions, and you've received both the ALARM and the OK email.
📸 Screenshots: the browser on `https://app.projectomega.shop`, the health-check page, the alarm email.
**Commits:** `feat(dns): https ingress with acm and ssl redirect` · `feat(healthcheck): route53 health check, cloudwatch alarm, sns`.

---

## 8. Day 4: monitoring + logging + dashboard (Task 3)

### 8.1 Secrets for Grafana

`secrets.tf`:
```hcl
resource "kubernetes_namespace_v1" "monitoring" {
  metadata { name = "monitoring" }
}

resource "random_password" "grafana_admin" {
  length  = 24
  special = false
}

resource "kubernetes_secret_v1" "grafana_admin" {
  metadata {
    name      = "grafana-admin"
    namespace = kubernetes_namespace_v1.monitoring.metadata[0].name
  }
  data = {
    admin-user     = "admin"
    admin-password = random_password.grafana_admin.result
  }
}

resource "kubernetes_secret_v1" "grafana_slack" {
  metadata {
    name      = "grafana-slack"
    namespace = kubernetes_namespace_v1.monitoring.metadata[0].name
  }
  data = { SLACK_WEBHOOK_URL = var.slack_webhook_url }   # variable is sensitive = true
}

output "grafana_admin_password" {
  value     = random_password.grafana_admin.result
  sensitive = true
}
```
> **Say this honestly in the README:** these values are in the Terraform state. The state bucket is encrypted, private and versioned. Next step: External Secrets Operator + AWS Secrets Manager.

### 8.2 kube-prometheus-stack

`monitoring.tf`: `helm_release "kube_prometheus_stack"`, repo `https://prometheus-community.github.io/helm-charts`, namespace `monitoring`, `depends_on` the secrets.

`helm-values/kube-prometheus-stack.yaml`:
```yaml
alertmanager:
  enabled: false              # Grafana does the alerting
defaultRules:
  create: false               # no Alertmanager to send them to; saves Prometheus CPU

# The EKS control plane is managed by AWS: these targets can't be scraped and would show as "down"
kubeControllerManager: { enabled: false }
kubeScheduler:         { enabled: false }
kubeEtcd:              { enabled: false }
kubeProxy:             { enabled: false }

prometheus:
  prometheusSpec:
    retention: 2d
    scrapeInterval: 30s
    serviceMonitorSelectorNilUsesHelmValues: false   # pick up ServiceMonitors from every release (podinfo)
    podMonitorSelectorNilUsesHelmValues: false
    resources:
      requests: { cpu: 200m, memory: 512Mi }
      limits:   { memory: 1Gi }

grafana:
  admin:
    existingSecret: grafana-admin
    userKey: admin-user
    passwordKey: admin-password
  envFromSecret: grafana-slack          # → $SLACK_WEBHOOK_URL inside Grafana
  additionalDataSources:
    - name: Loki
      uid: loki
      type: loki
      url: http://loki.monitoring.svc.cluster.local:3100
  sidecar:
    dashboards:
      enabled: true
      label: grafana_dashboard
      searchNamespace: ALL
    alerts:
      enabled: true                     # loads alert rules / contact points from labelled ConfigMaps
      label: grafana_alert
      searchNamespace: ALL
  resources:
    requests: { cpu: 50m, memory: 128Mi }
    limits:   { memory: 256Mi }
```
**Check:** `kubectl -n monitoring get pods`, then
```bash
kubectl -n monitoring port-forward svc/kube-prometheus-stack-grafana 3000:80
terraform output -raw grafana_admin_password
```
Open http://localhost:3000 → *Connections → Data sources*: Prometheus and Loki are listed.

### 8.3 Turn on podinfo metrics
In `podinfo.yaml` set `serviceMonitor.enabled: true` and add `helm_release.kube_prometheus_stack` to podinfo's `depends_on`.
**Check:** port-forward Prometheus (`svc/kube-prometheus-stack-prometheus 9090`) → *Status → Targets*: `serviceMonitor/app/podinfo` is UP. Run the query `http_request_duration_seconds_count`.

### 8.4 Loki (single binary) + Alloy

`helm-values/loki.yaml` (chart `grafana/loki`, repo `https://grafana.github.io/helm-charts`):
```yaml
deploymentMode: SingleBinary
loki:
  auth_enabled: false
  commonConfig:
    replication_factor: 1
  storage:
    type: filesystem
  schemaConfig:
    configs:
      - from: "2024-01-01"
        store: tsdb
        object_store: filesystem
        schema: v13
        index: { prefix: index_, period: 24h }
  limits_config:
    retention_period: 48h
singleBinary:
  replicas: 1
  persistence:
    enabled: false          # no EBS CSI driver needed; logs are lost if the pod restarts (documented limitation)
  resources:
    requests: { cpu: 100m, memory: 256Mi }
    limits:   { memory: 512Mi }
# turn off the scalable/simple-scalable parts and extras
backend: { replicas: 0 }
read:    { replicas: 0 }
write:   { replicas: 0 }
gateway:      { enabled: false }
chunksCache:  { enabled: false }
resultsCache: { enabled: false }
lokiCanary:   { enabled: false }
test:         { enabled: false }
```

`helm-values/alloy.yaml` (chart `grafana/alloy`):
```yaml
controller:
  type: deployment
  replicas: 1          # one replica tails every pod through the API → no duplicate logs
alloy:
  configMap:
    content: |
      discovery.kubernetes "pods" {
        role = "pod"
      }

      discovery.relabel "pods" {
        targets = discovery.kubernetes.pods.targets
        rule {
          source_labels = ["__meta_kubernetes_namespace"]
          target_label  = "namespace"
        }
        rule {
          source_labels = ["__meta_kubernetes_pod_name"]
          target_label  = "pod"
        }
        rule {
          source_labels = ["__meta_kubernetes_pod_container_name"]
          target_label  = "container"
        }
        rule {
          source_labels = ["__meta_kubernetes_pod_label_app_kubernetes_io_name"]
          target_label  = "app"
        }
      }

      loki.source.kubernetes "pods" {
        targets    = discovery.relabel.pods.output
        forward_to = [loki.write.default.receiver]
      }

      loki.write "default" {
        endpoint {
          url = "http://loki.monitoring.svc.cluster.local:3100/loki/api/v1/push"
        }
      }
```
> Pass this file with `file()`, **not** `templatefile()`: `templatefile` would try to read `${…}`-style text as Terraform variables.

**Check:** Grafana → *Explore* → Loki → `{namespace="app"}` shows podinfo's JSON logs.

### 8.5 The dashboard

**How (the practical way):** build it in the Grafana UI, then export the JSON into the repo so it's provisioned as code.
1. In Grafana: *Dashboards → New*. Add the variables `namespace` (default `app`) and `pod` (`label_values(kube_pod_info{namespace="$namespace"}, pod)`).
2. Add these panels:

| Row | Panel | Query |
|---|---|---|
| Overview | Ready replicas | `kube_deployment_status_replicas_ready{namespace="$namespace"}` |
| | Pod restarts (1h) | `sum(increase(kube_pod_container_status_restarts_total{namespace="$namespace"}[1h]))` |
| | Requests/s | `sum(rate(http_request_duration_seconds_count{namespace="$namespace"}[1m]))` |
| | Error rate % | `100 * sum(rate(http_request_duration_seconds_count{namespace="$namespace",status=~"5.."}[5m])) / sum(rate(http_request_duration_seconds_count{namespace="$namespace"}[5m]))` |
| Resources | CPU % of limit (per pod) | `100 * sum by(pod)(rate(container_cpu_usage_seconds_total{namespace="$namespace",container!=""}[2m])) / sum by(pod)(kube_pod_container_resource_limits{namespace="$namespace",resource="cpu"})` |
| | Memory % of limit | `100 * sum by(pod)(container_memory_working_set_bytes{namespace="$namespace",container!=""}) / sum by(pod)(kube_pod_container_resource_limits{namespace="$namespace",resource="memory"})` |
| | CPU throttling % | `100 * sum by(pod)(rate(container_cpu_cfs_throttled_periods_total{namespace="$namespace"}[2m])) / sum by(pod)(rate(container_cpu_cfs_periods_total{namespace="$namespace"}[2m]))` |
| | Node CPU / memory | `1 - avg by(instance)(rate(node_cpu_seconds_total{mode="idle"}[2m]))` and `1 - node_memory_MemAvailable_bytes / node_memory_MemTotal_bytes` |
| Traffic | RPS by status code | `sum by(status)(rate(http_request_duration_seconds_count{namespace="$namespace"}[1m]))` |
| | Latency p50/p95/p99 | `histogram_quantile(0.95, sum by(le)(rate(http_request_duration_seconds_bucket{namespace="$namespace"}[5m])))` (repeat for 0.5, 0.99) |
| Logs | Log lines/s by pod | `sum by(pod)(rate({namespace="$namespace"}[1m]))` |
| | Error logs | `{namespace="$namespace"} \| json \| level=~"error\|warn"` |
| | All app logs | `{namespace="$namespace", pod=~"$pod"}` |

3. *Share → Export → JSON* (leave "Export for sharing externally" **off**, so the datasource UIDs stay fixed) → save as `dashboards/podinfo-overview.json`.
4. Provision it with Terraform:
```hcl
resource "kubernetes_config_map_v1" "dashboard_podinfo" {
  metadata {
    name      = "dashboard-podinfo"
    namespace = "monitoring"
    labels    = { grafana_dashboard = "1" }
  }
  data = { "podinfo-overview.json" = file("${path.module}/../../dashboards/podinfo-overview.json") }
}
```
**Why the throttling panel matters:** it explains the load-test results on Day 6. With a 200m CPU limit, podinfo is throttled long before the node is busy.

**Done when:** after a fresh `terraform apply`, the dashboard shows up by itself with live CPU, memory, RPS, latency and logs.
📸 Screenshot the full dashboard while some traffic is running (`hey`/`k6` for one minute).
**Commits:** `feat(monitoring): kube-prometheus-stack` · `feat(logging): loki single-binary and alloy` · `feat(monitoring): podinfo servicemonitor and dashboard`.

---

## 9. Day 5: alerting to Slack (Task 4)

### 9.1 Alerting provisioned as code

All three files are loaded into Grafana by the sidecar from ConfigMaps labelled `grafana_alert: "1"`.

`alerting/contact-points.yaml`:
```yaml
apiVersion: 1
contactPoints:
  - orgId: 1
    name: slack-alerts
    receivers:
      - uid: slack-alerts
        type: slack
        settings:
          url: ${SLACK_WEBHOOK_URL}     # Grafana fills this in from the env var; the real URL is never in Git
          title: '{{ template "default.title" . }}'
          text: '{{ template "default.message" . }}'
```

`alerting/policies.yaml`:
```yaml
apiVersion: 1
policies:
  - orgId: 1
    receiver: slack-alerts
    group_by: ["alertname", "pod"]
    group_wait: 30s
    group_interval: 5m
    repeat_interval: 4h
```

`alerting/rules.yaml`:
```yaml
apiVersion: 1
groups:
  - orgId: 1
    name: app-resources
    folder: Alerts
    interval: 1m
    rules:
      - uid: app-high-cpu
        title: High CPU usage
        condition: C
        for: 2m
        data:
          - refId: A
            relativeTimeRange: { from: 300, to: 0 }
            datasourceUid: prometheus
            model:
              refId: A
              instant: true
              expr: >
                100 * sum by(namespace, pod)(rate(container_cpu_usage_seconds_total{namespace="app",container!=""}[2m]))
                / sum by(namespace, pod)(kube_pod_container_resource_limits{namespace="app",resource="cpu"})
          - refId: C
            datasourceUid: __expr__
            model:
              refId: C
              type: threshold
              expression: A
              conditions:
                - evaluator: { type: gt, params: [80] }
        noDataState: OK
        execErrState: Error
        labels: { severity: warning, team: platform }
        annotations:
          summary: "CPU of {{ $labels.pod }} is {{ printf \"%.0f\" $values.A.Value }}% of its limit"
          runbook: "Check the dashboard; scale replicas or raise the CPU limit"

      - uid: app-high-memory
        title: High memory usage
        condition: C
        for: 2m
        data:
          - refId: A
            relativeTimeRange: { from: 300, to: 0 }
            datasourceUid: prometheus
            model:
              refId: A
              instant: true
              expr: >
                100 * sum by(namespace, pod)(container_memory_working_set_bytes{namespace="app",container!=""})
                / sum by(namespace, pod)(kube_pod_container_resource_limits{namespace="app",resource="memory"})
          - refId: C
            datasourceUid: __expr__
            model:
              refId: C
              type: threshold
              expression: A
              conditions:
                - evaluator: { type: gt, params: [80] }
        noDataState: OK
        execErrState: Error
        labels: { severity: warning, team: platform }
        annotations:
          summary: "Memory of {{ $labels.pod }} is {{ printf \"%.0f\" $values.A.Value }}% of its limit"
```
> **Bonus rules** (same shape, cheap to add): 5xx rate > 5% for 5m, and `increase(kube_pod_container_status_restarts_total{namespace="app"}[10m]) > 0`.
> `datasourceUid: prometheus` is the UID kube-prometheus-stack gives its Prometheus datasource. Check it under *Connections → Data sources*.

`alerting.tf`:
```hcl
resource "kubernetes_config_map_v1" "grafana_alerting" {
  metadata {
    name      = "grafana-alerting"
    namespace = "monitoring"
    labels    = { grafana_alert = "1" }
  }
  data = {
    "contact-points.yaml" = file("${path.module}/../../alerting/contact-points.yaml")
    "policies.yaml"       = file("${path.module}/../../alerting/policies.yaml")
    "rules.yaml"          = file("${path.module}/../../alerting/rules.yaml")
  }
}
```
> Use `file()`. With `templatefile()`, `${SLACK_WEBHOOK_URL}` and `{{ }}` would break.

### 9.2 Test both alerts

1. **Contact point:** Grafana → *Alerting → Contact points → slack-alerts → Test*. A message arrives in `#alerts`.
2. **CPU and memory**, using a temporary stress pod (it lives in `app`, so the rules see it):
```bash
kubectl -n app run stress --image=polinux/stress --restart=Never \
  --overrides='{"spec":{"containers":[{"name":"stress","image":"polinux/stress",
    "command":["stress","--cpu","1","--vm","1","--vm-bytes","110M","--vm-hang","0"],
    "resources":{"limits":{"cpu":"200m","memory":"128Mi"},"requests":{"cpu":"100m","memory":"64Mi"}}}]}}'
# ~3–4 min: Pending → Firing → Slack messages for CPU and memory
kubectl -n app delete pod stress
# ~2–3 min: "Resolved" messages in Slack
```
3. CPU also fires naturally during the Day 6 load test. Screenshot that as well.

**Done when:** Slack shows **Firing** and **Resolved** for both rules.
📸 Screenshots: the Slack messages, and the Grafana alert list.
**Commits:** `feat(alerting): slack contact point from secret env` · `feat(alerting): high cpu and memory rules`.

---

## 10. Day 6: load testing (Task 6)

### 10.1 Two scenarios, two questions
| Script | Model | Answers |
|---|---|---|
| `k6-ramping-vus.js` | Closed: N users, each request → wait 1 s | "How many **concurrent users** before latency/errors degrade?" |
| `k6-arrival-rate.js` | Open: fixed requests/s, whatever the latency | "What **RPS** can it sustain? Where is the knee?" |

**Why both:** with a closed model, a slow server slows down the test itself (users wait), which hides problems. The open model keeps pushing at the set rate and shows the real breaking point.

`load-test/k6-ramping-vus.js`:
```js
import http from 'k6/http';
import { check, sleep } from 'k6';

const BASE = __ENV.BASE_URL || 'https://app.projectomega.shop';

export const options = {
  stages: [
    { duration: '2m', target: 10 },
    { duration: '2m', target: 50 },
    { duration: '2m', target: 100 },
    { duration: '2m', target: 200 },
    { duration: '2m', target: 400 },
    { duration: '1m', target: 0 },
  ],
  thresholds: {
    http_req_failed:   ['rate<0.01'],
    http_req_duration: ['p(95)<500'],
  },
  summaryTrendStats: ['avg', 'min', 'med', 'p(90)', 'p(95)', 'p(99)', 'max'],
};

export default function () {
  const res = http.get(`${BASE}/`);
  check(res, { 'status is 200': (r) => r.status === 200 });
  sleep(1);
}
```

`load-test/k6-arrival-rate.js`:
```js
import http from 'k6/http';
import { check } from 'k6';

const BASE = __ENV.BASE_URL || 'https://app.projectomega.shop';

export const options = {
  scenarios: {
    rps_ramp: {
      executor: 'ramping-arrival-rate',
      startRate: 50,
      timeUnit: '1s',
      preAllocatedVUs: 200,
      maxVUs: 2000,
      stages: [
        { duration: '2m', target: 100 },
        { duration: '2m', target: 250 },
        { duration: '2m', target: 500 },
        { duration: '2m', target: 1000 },
        { duration: '1m', target: 0 },
      ],
    },
  },
  thresholds: {
    http_req_failed:   ['rate<0.01'],
    http_req_duration: ['p(95)<500'],
  },
  summaryTrendStats: ['avg', 'med', 'p(95)', 'p(99)', 'max'],
};

export default function () {
  const res = http.get(`${BASE}/`);
  check(res, { 'status is 200': (r) => r.status === 200 });
}
```

### 10.2 Run it
```bash
ulimit -n 65535                                   # macOS: allow many open connections
cd load-test
K6_WEB_DASHBOARD=true K6_WEB_DASHBOARD_EXPORT=results/ramping-vus-report.html \
  k6 run --summary-export results/ramping-vus-summary.json k6-ramping-vus.js
K6_WEB_DASHBOARD=true K6_WEB_DASHBOARD_EXPORT=results/arrival-rate-report.html \
  k6 run --summary-export results/arrival-rate-summary.json k6-arrival-rate.js
```
- Keep the Grafana dashboard open with the time range set to the test window. **Screenshot it at each stage.**
- Note the exact start/end times. Write down when Slack alerts fired.
- **Watch the client too:** if your laptop's CPU is at 100% or k6 warns about "dropped iterations", the bottleneck is the client, not the app. Say so in the report. For a cleaner test, run k6 from a small EC2 instance in another region.
- Test only `/` (cheap) and, optionally, a heavier route like `/api/info`. Never test a site that isn't yours.

### 10.3 Find the degradation point
The point where any of these starts first:
- p95 latency jumps above ~2–3× its baseline,
- `http_req_failed` goes above 0 (look for 502/503/504 from the ALB),
- achieved RPS stops increasing while the target rate keeps going up,
- in Grafana: **CPU throttling** rises and CPU hits ~100% of the 200m limit.

The expected story (confirm it with your numbers): **2 pods × 200m CPU is the bottleneck**, long before the nodes or the ALB. That's the "default configuration" answer.

### 10.4 `docs/load-test-report.md` template
```markdown
## Setup
Tool: k6 vX · Client: <laptop/EC2, region> · Target: https://app.projectomega.shop/
App: podinfo, 2 replicas, requests 100m/64Mi, limits 200m/128Mi, 2 × t3a.medium Spot

## Results
| Stage | VUs / target RPS | Achieved RPS | avg | p95 | p99 | Error % | Pod CPU % of limit |
|---|---|---|---|---|---|---|---|

Total requests · Peak RPS · Overall error rate

## Degradation point
"Performance degrades from ~X RPS / ~Y concurrent users: p95 goes from A ms to B ms,
CPU throttling reaches Z%…" (+ Grafana screenshot)

## Observations
## Improvements (in order of impact)
1. HPA on CPU (needs metrics-server) + more replicas
2. Raise/remove the CPU limit (keep requests): throttling is the main cause
3. Cluster Autoscaler/Karpenter so new pods have room
4. Caching/CDN (CloudFront) for static or cacheable responses
5. Re-run after each change and compare
```
**Done when:** the report has real numbers, a degradation point, and screenshots.
**Commits:** `test(load): k6 scenarios` · `docs(load): load test report and results`.

---

## 11. Day 7: documentation, CI, polish, cleanup (Task 7)

### 11.1 CI (no AWS credentials needed)
`.github/workflows/ci.yml`:
```yaml
name: ci
on: [push, pull_request]
jobs:
  terraform:
    runs-on: ubuntu-latest
    strategy:
      matrix:
        stack: [bootstrap, 01-infra, 02-platform]
    steps:
      - uses: actions/checkout@v4
      - uses: hashicorp/setup-terraform@v3
      - run: terraform fmt -check -recursive
        working-directory: terraform
      - run: terraform init -backend=false && terraform validate
        working-directory: terraform/${{ matrix.stack }}
      - uses: terraform-linters/setup-tflint@v4
      - run: tflint --init && tflint
        working-directory: terraform/${{ matrix.stack }}
  secrets:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
        with: { fetch-depth: 0 }
      - uses: gitleaks/gitleaks-action@v2
        env: { GITHUB_TOKEN: "${{ secrets.GITHUB_TOKEN }}" }
```
A green CI badge at the top of the README is a cheap signal of quality.

### 11.2 Makefile (reproducibility in one command each)
```makefile
BACKEND := -backend-config=../backend.hcl
bootstrap: ; cd terraform/bootstrap   && terraform init $(BACKEND) && terraform apply
infra:     ; cd terraform/01-infra    && terraform init $(BACKEND) && terraform apply
platform:  ; cd terraform/02-platform && terraform init $(BACKEND) && terraform apply
kubeconfig:; aws eks update-kubeconfig --name eks-platform --region eu-central-1
grafana:   ; kubectl -n monitoring port-forward svc/kube-prometheus-stack-grafana 3000:80
destroy:
	cd terraform/02-platform && terraform destroy
	@echo "Check that no ALB is left:"; aws elbv2 describe-load-balancers --query 'LoadBalancers[].LoadBalancerName'
	cd terraform/01-infra && terraform destroy
```

### 11.3 README: final sections (the task lists them all)
- [ ] Overview + **architecture diagram** (the Mermaid charts you have; update them for Pod Identity, ExternalDNS, the Alloy Deployment and health check in 02-platform)
- [ ] **Engineering decisions** (from `docs/decisions.md`: the table in section 1 of this file, with the reasons)
- [ ] Prerequisites with versions
- [ ] Step-by-step deploy (Makefile + the raw commands), including the **manual steps**: GoDaddy NS, Slack webhook, SNS email confirmation
- [ ] How to open Grafana + the admin password command
- [ ] Monitoring: what the dashboard shows (screenshot)
- [ ] Alerting: rules, thresholds, **how to supply the webhook** (`export TF_VAR_slack_webhook_url=…`), how to test (stress pod), Slack screenshot
- [ ] Domain + health check: the DNS chain, ACM, Route 53 check, alarm, how to test
- [ ] Load test summary + link to the full report
- [ ] Security section
- [ ] **Limitations** + **What I would do next**: HA NAT, Karpenter/HPA, ArgoCD, External Secrets, AMP/S3-backed Loki, WAF, CI with OIDC → plan/apply
- [ ] **Destroy/cleanup**, in order, with the orphaned-ALB check
- [ ] **Not finished** (if anything): what's left and how you'd do it. The task explicitly asks for this.
- [ ] Fix the items in [section 2](#2-changes-vs-the-first-plan-update-the-readme-too) (remove `/stress/cpu`, etc.)

### 11.4 Final checks
```bash
terraform fmt -recursive -check terraform
pre-commit run --all-files
gitleaks detect --source . --log-opts="--all"      # scans the whole git history
git log --oneline                                   # readable, one topic per commit
# Fresh clone test: clone into /tmp, copy only tfvars/backend.hcl, run make infra platform
```
- Search the repo for your account ID, email and webhook: `git grep -nE '[0-9]{12}|hooks.slack.com|@gmail'` should find nothing.
- Tag the release: `git tag v1.0 && git push --tags`.

### 11.5 Cleanup (in this order)
1. `terraform destroy` in **02-platform**. podinfo goes first, so the LBC deletes the ALB and ExternalDNS deletes the record.
2. Check: `aws elbv2 describe-load-balancers` and `aws ec2 describe-network-interfaces --filters Name=vpc-id,Values=<vpc>` are empty.
3. `terraform destroy` in **01-infra**.
4. Only when **completely** done (after the review): empty the bucket (versioned objects too), `terraform destroy` in **bootstrap**, and reset GoDaddy's nameservers to the defaults.

> **Ask the reviewers:** do they want the URL live during review? If so, keep it running (about $5–6/day). If not, destroy it and rely on the screenshots.

---

## 12. Requirement → deliverable checklist

| # | Requirement (from the PDF) | Where it's done | Proof |
|---|---|---|---|
| 1 | EKS with the Terraform EKS module | `01-infra/eks.tf` | `terraform-aws-modules/eks/aws` pinned |
| 1 | 2 Spot nodes | node group `capacity_type = SPOT`, size 2 | `kubectl get nodes` screenshot |
| 1 | Small, suitable instance type | `t3a.medium`/`t3.medium` + reasoning | README decisions |
| 2 | Any simple app | podinfo | — |
| 2 | Deployed with `helm_release` via Terraform | `02-platform/app.tf` | code |
| 3 | Logs in Grafana | Loki + Alloy | dashboard logs panel |
| 3 | CPU, memory + other metrics | kube-prometheus-stack + ServiceMonitor | dashboard screenshot |
| 3 | A Grafana dashboard for the app | `dashboards/podinfo-overview.json` (provisioned) | screenshot |
| 4 | ≥ 2 alerts: high CPU, high memory | `alerting/rules.yaml` | Slack screenshots |
| 4 | Notifications to Slack | `alerting/contact-points.yaml` | Slack screenshots |
| 4 | No secrets in the repo | `TF_VAR_*`, K8s Secret, gitignore, gitleaks, CI | clean `gitleaks` run |
| 5 | AWS Load Balancer Controller | `02-platform/lb-controller.tf` | — |
| 5 | Public exposure | ALB Ingress | — |
| 5 | Public domain | `app.projectomega.shop` (ACM + ExternalDNS) | browser screenshot |
| 5 | External health check | Route 53 health check + alarm | console + email screenshots |
| 6 | Tool + config | k6, 2 scripts | `load-test/` |
| 6 | Requests/concurrency, RPS, response time, error rate | k6 summaries | report tables |
| 6 | Degradation point | report | Grafana screenshot |
| 6 | Observations + improvements | report | — |
| 7 | Architecture, prerequisites, deploy, monitoring/alerting, domain/HC, load test, limitations, destroy | README | — |
| — | Not finished → what's left and how | README | — |

---

## 13. Cost

| Resource (eu-central-1) | ≈ $/day |
|---|---|
| EKS control plane | 2.40 |
| NAT gateway (hours + some data) | ~1.30 |
| ALB | ~0.60 |
| 2 × t3a.medium Spot | ~0.70 |
| Public IPv4 addresses (NAT, ALB) | ~0.40 |
| EBS volumes for nodes (2 × 20 GiB gp3) | ~0.10 |
| Route 53 zone + health check, CloudWatch alarm | ~0.10 |
| **Total** | **≈ $5.5/day** |

**Destroy `02-platform` + `01-infra` at the end of each working day** if you're not using them overnight (re-create takes ~20 min). The budget alarm in `bootstrap` warns you at 80% of $30.

---

## 14. Troubleshooting: the common traps

| Symptom | Cause | Fix |
|---|---|---|
| `terraform plan` in 02-platform: "cluster unreachable" / `Unauthorized` | Token expired, or your IP isn't in `admin_cidrs` | Use `exec` auth (done); update `admin_cidrs` when your IP changes |
| ACM validation hangs for 45 min | GoDaddy delegation not active yet | `dig NS projectomega.shop @8.8.8.8 +short`; wait, then re-apply |
| Ingress has no address | Subnet tags missing, or the LBC lacks permissions | Check `kubernetes.io/role/elb` tags; read the LBC logs for `AccessDenied` |
| `failed calling webhook "mservice.elbv2.k8s.aws"` | podinfo installed before the LBC was ready | `depends_on = [helm_release.lbc]` (done); re-apply |
| `no matches for kind "ServiceMonitor"` | podinfo installed before kube-prometheus-stack | `depends_on` the kps release |
| Pods stuck `Pending`: "Too many pods" | ENI pod limit (17/node on t3a.medium) | Turn off extras; enable VPC CNI prefix delegation |
| Pods `Pending`: "Insufficient memory" | Monitoring requests too big | Lower requests in the values files |
| Loki pod `Pending` on a PVC | Persistence still on, and there's no EBS CSI driver | `singleBinary.persistence.enabled: false` (or add the `aws-ebs-csi-driver` addon) |
| Duplicate log lines | Alloy as a DaemonSet with `loki.source.kubernetes` | 1-replica Deployment (done) |
| Slack contact point fails | The env var isn't set or isn't interpolated | `kubectl -n monitoring exec deploy/kube-prometheus-stack-grafana -c grafana -- printenv SLACK_WEBHOOK_URL`; check the sidecar logs |
| Alert always "No data" | Wrong datasource UID or label names | Run the query in Explore first; check the Prometheus UID |
| Health-check alarm "Insufficient data" | Alarm created outside us-east-1 | `provider = aws.use1` (done) |
| `destroy` of 01-infra hangs on subnets/SGs | ALB/ENIs left over by the LBC | Destroy 02-platform first; delete the leftover ALB and its SGs by hand |
| Spot node replaced in the middle of a demo | Spot interruption | Normal: 2 replicas + anti-affinity + PDB keep the app up. Mention it as a feature |

---

## 15. If you run out of time

The task says partial work is fine **if you explain what's missing**. Priority order (each one builds on the one before):

1. **Task 1 (EKS)** → 2. **Task 2 (app)** → 3. **Task 5 (public domain + health check)** → 4. **Task 3 (dashboard)** → 5. **Task 4 (Slack alerts)** → 6. **Task 7 (README)** → 7. **Task 6 (load test)**

Whatever happens, keep **Day 7 for documentation**: a clear README with honest "what's left and how I'd finish it" notes scores better than an extra feature with no docs.
