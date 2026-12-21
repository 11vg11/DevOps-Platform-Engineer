# EKS platform on Spot: Terraform, Helm, Grafana and Slack alerts

An Amazon EKS cluster on two Spot nodes, built entirely with Terraform. A small web app runs on it
behind HTTPS on a public domain, with metrics, logs, a Grafana dashboard, CPU and memory alerts to
Slack, an external health check and a load test.

DevOps / Platform Engineer assignment. Every task is done and was verified on a live cluster on
21 December 2026. The cluster was then destroyed: everything below can be rebuilt with four
`terraform apply` runs (≈ 25 minutes).

| # | Task | Status | Proof |
|---|---|---|---|
| 1 | EKS with the Terraform EKS module, 2 Spot nodes, small instance type | ✅ | [nodes](docs/screenshots/deploy-evidence-2026-12-21.txt) |
| 2 | App deployed by Terraform with `helm_release` | ✅ | [`apps/app-api/terraform/main.tf`](apps/app-api/terraform/main.tf) |
| 3 | Logs, CPU, memory and more in a Grafana dashboard | ✅ | [dashboard](docs/screenshots/grafana-dashboard-load-test.jpg), [logs](docs/screenshots/grafana-logs.jpg) |
| 4 | High CPU and high memory alerts to Slack, no secrets in git | ✅ | [CPU alert](docs/screenshots/alert-high-cpu-history.jpg), [memory alert](docs/screenshots/alert-high-memory-history.jpg), [Slack messages](docs/screenshots/slack-alerts.jpg) |
| 5 | AWS Load Balancer Controller, public domain, external health check | ✅ | [checks](docs/screenshots/deploy-evidence-2026-12-21.txt), [failover tests](docs/screenshots/smoke-test-2026-12-21.txt) |
| 6 | Load test with results, degradation point, improvements | ✅ | [load-test/RESULTS.md](load-test/RESULTS.md) |
| 7 | Documentation | ✅ | this file |

## Contents

1. [Architecture](#1-architecture)
2. [Repository layout and Terraform layers](#2-repository-layout-and-terraform-layers)
3. [Engineering decisions](#3-engineering-decisions)
4. [Prerequisites](#4-prerequisites)
5. [Deploy](#5-deploy)
6. [Access and verification](#6-access-and-verification)
7. [Monitoring and logging](#7-monitoring-and-logging)
8. [Alerting](#8-alerting)
9. [Domain, TLS and health check](#9-domain-tls-and-health-check)
10. [Load test](#10-load-test)
11. [Security](#11-security)
12. [Cost](#12-cost)
13. [Destroy and cleanup](#13-destroy-and-cleanup)
14. [Limitations and next steps](#14-limitations-and-next-steps)
15. [Troubleshooting](#15-troubleshooting)

---

## 1. Architecture

```mermaid
flowchart LR
    user(["Browser / k6"])
    hc(["Route 53 health checkers<br/>8 AWS regions"])
    slack(["Slack #alerts"])

    subgraph aws["AWS eu-central-1"]
        r53["Route 53 zone<br/>projectomega.shop"]
        acm["ACM certificate<br/>apex + wildcard"]

        subgraph vpc["VPC 10.0.0.0/16, 2 AZs"]
            subgraph pub["Public subnets"]
                alb["ALB<br/>:443 TLS 1.3, :80 → 301"]
                nat["NAT gateway"]
            end
            subgraph priv["Private subnets: EKS, 2 × t3.medium Spot"]
                app["podinfo × 2<br/>ns app"]
                lbc["LB Controller"]
                edns["ExternalDNS"]
                prom["Prometheus"]
                graf["Grafana"]
                loki["Loki"]
                alloy["Alloy"]
            end
        end
    end

    user -->|"1 DNS"| r53
    user -->|"2 HTTPS"| alb
    hc -->|"GET /healthz every 30 s"| alb
    acm -.-> alb
    alb -->|"3 pod IP"| app
    alb --> graf
    lbc -.->|creates| alb
    edns -.->|"writes A/AAAA"| r53
    prom -->|"scrape /metrics"| app
    alloy -->|"pod logs"| loki
    graf --> prom
    graf --> loki
    graf -->|"alerts"| slack
    priv -.->|egress| nat
```

**In plain words**

- **Terraform creates everything**, in four layers with separate state (next section).
- **EKS** runs on **2 Spot nodes** (`t3.medium`, one per availability zone) in private subnets.
  Only the load balancer is public.
- The **AWS Load Balancer Controller** turns the app's `Ingress` into an **ALB** with an
  **ACM** certificate. **ExternalDNS** points `app.projectomega.shop` and `grafana.projectomega.shop`
  at it. Both hosts share **one ALB** (ingress group), which saves about $18 a month.
- The ALB sends traffic **straight to pod IPs** (`target-type: ip`), possible because the VPC CNI
  gives every pod a real VPC address.
- **Prometheus** scrapes the app and the cluster, **Alloy** ships pod logs to **Loki**, **Grafana**
  shows both and sends **alerts to Slack**.
- **Route 53 health checkers** in 8 regions call `/healthz` from outside AWS's network.

---

## 2. Repository layout and Terraform layers

```text
.
+-- infra/
|   +-- bootstrap/          Layer 0, once: S3 state bucket, Route 53 zone, $20 budget alert,
|                           read-only GitHub OIDC role for CI plans
|   +-- modules/            network (VPC), eks (cluster + Spot node group), dns (ACM)
|   +-- envs/dev/           Layer 1 root: calls network -> eks, and dns
+-- platform/
|   +-- modules/            aws-lb-controller, external-dns, monitoring, alerting
|   +-- values/             Helm values and Grafana alerting files (our settings only)
|   +-- dashboards/         app-api.json, provisioned into Grafana
|   +-- envs/dev/           Layer 2 root
+-- apps/app-api/
|   +-- terraform/          Layer 3 root: helm_release podinfo + Route 53 health check
|   +-- values/podinfo.yaml
+-- load-test/              k6 script, runner, results and RESULTS.md
+-- docs/screenshots/       Evidence: dashboard, logs, alerts, command outputs
+-- .github/workflows/      ci.yml: fmt, validate, tflint · security.yml: leak and vulnerability scans
|                           terraform-plan.yml: plan on PRs through OIDC
+-- .pre-commit-config.yaml The same checks before every commit
```

```mermaid
flowchart LR
    b["<b>0 · infra/bootstrap</b><br/>state bucket · DNS zone · budget<br/><i>long-lived</i>"]
    i["<b>1 · infra/envs/dev</b><br/>VPC · EKS · 2 Spot nodes · ACM"]
    p["<b>2 · platform/envs/dev</b><br/>LB Controller · ExternalDNS<br/>Prometheus · Grafana · Loki · Alloy · alerts"]
    a["<b>3 · apps/app-api/terraform</b><br/>podinfo · health check"]
    b --> i --> p --> a
```

| Layer | Root to apply | State key | Tasks |
|---|---|---|---|
| 0 · Bootstrap | `infra/bootstrap` | `bootstrap.tfstate` | foundation |
| 1 · Infra | `infra/envs/dev` | `infra/dev.tfstate` | 1, 5 |
| 2 · Platform | `platform/envs/dev` | `platform/dev.tfstate` | 3, 4, 5 |
| 3 · App | `apps/app-api/terraform` | `apps/app-api/dev.tfstate` | 2, 5 |

**Why separate layers?** The Helm and Kubernetes providers need a cluster that already exists.
Creating the cluster and installing into it from one state makes `plan` fail on a fresh account and
makes `destroy` fragile. Separate layers also mean the app can be redeployed in seconds without
touching the cluster, and destroying in reverse order lets the controllers clean up the ALB and DNS
records they created. Layers 2 and 3 read layer 1's outputs through `terraform_remote_state`, so
nothing is copied by hand.

Every module has `main.tf`, `variables.tf`, `outputs.tf` and `versions.tf`. Modules are thin: they
wrap the community modules and upstream charts and expose only the inputs used here. Every
module, chart and provider version is pinned.

---

## 3. Engineering decisions

| Decision | Why | Trade-off |
|---|---|---|
| **`t3.medium` Spot**, with `t3a.medium` as a second type | Smallest size that fits the app plus the monitoring stack: 2 vCPU, 4 GiB, **17 pods per node** (VPC CNI limit). `t3.small` allows only 11 pods, too few. Two types give Spot two capacity pools | Spot nodes can be reclaimed with 2 min notice: covered by 2 replicas, a spread rule and a PodDisruptionBudget |
| **EKS module v21, Kubernetes 1.37** | Current module and a version in standard support (extended support costs 6× more) | |
| **Pod Identity** for the LB Controller and ExternalDNS | Newer and simpler than IRSA: no OIDC trust policy per role, one EKS add-on. The IRSA OIDC provider is switched off (`enable_irsa = false`), so no unused IAM trust endpoint exists | Requires the `eks-pod-identity-agent` add-on |
| **ExternalDNS** for app records | The ALB is created by the controller after Terraform has planned, so Terraform cannot know its address. ExternalDNS writes the record once the ALB exists and deletes it when the Ingress goes | One more controller, scoped to this zone only |
| **One ALB for app and Grafana** (`group.name`) | One load balancer instead of two (~$18/month less) | Both share listeners; fine for one team |
| **Hosted zone in bootstrap** | A recreated zone gets 4 new nameservers, and GoDaddy would need updating each time | |
| **Health check in the app layer** | It checks the app: created earlier, it would report unhealthy until the app exists | |
| **podinfo** as the app | Made for Kubernetes demos: `/healthz`, `/readyz`, Prometheus metrics, JSON logs | |
| **Grafana alerting** (no Alertmanager) | Task asks for alerts *in Grafana*; one place for dashboards and alerts | Prometheus rule alerts would need Alertmanager |
| **Alert rules as % of the pod limit** | 90% of a pod's own limit means throttling (CPU) or an OOM kill (memory) is near, whatever the node looks like | Pods without limits are not covered |
| **Alerts and dashboards as code** via Grafana sidecars | ConfigMaps/Secrets labelled `grafana_dashboard` / `grafana_alert` are loaded live; other modules add alerts without touching the Grafana release | |
| **Loki single binary, Alloy as one Deployment** | Smallest working setup for 2 nodes. Alloy reads logs through the Kubernetes API: no hostPath mount, no root on nodes | Does not scale: at real volume use Loki on S3 and Alloy as a DaemonSet |
| **No persistent volumes** | The cluster has no EBS CSI driver, which keeps IAM and cost down | Metrics and logs are lost when Prometheus or Loki restart (2-day retention anyway) |
| **Single NAT gateway** | Saves about $38/month (a second NAT at $0.052/h) | Not highly available |
| **S3 state with native locking** (`use_lockfile`) | No DynamoDB table needed (Terraform ≥ 1.10) | |

---

## 4. Prerequisites

- An AWS account and an IAM identity allowed to create VPC, EKS, IAM, Route 53, ACM, S3 and budget
  resources. This repo uses the CLI profile `eks-platform`.
- A domain. Here: `projectomega.shop`, registered at GoDaddy, DNS served by Route 53.
- A Slack workspace with an [Incoming Webhook](https://api.slack.com/messaging/webhooks) for the
  alerts channel.
- Tools (versions used):

| Tool | Version |
|---|---|
| Terraform | 1.17 (≥ 1.10 needed for S3 native locking) |
| AWS CLI | v2 |
| kubectl | 1.37 |
| Helm | 3.x / 4.x (only for inspecting; Terraform installs the charts) |
| k6 | 2.x (load test only) |
| pre-commit, gitleaks, tflint | optional, for the local checks |

---

## 5. Deploy

### 5.1 Secrets and settings (never committed)

```bash
export AWS_PROFILE=eks-platform
cp .env.example .env && chmod 600 .env    # put the real Slack webhook in .env
source .env                               # sets TF_VAR_slack_webhook_url
```

| File (git-ignored) | Copy from | Holds |
|---|---|---|
| `.env` | `.env.example` | Slack webhook (`TF_VAR_slack_webhook_url`) |
| `backend.hcl` | `backend.hcl.example` | State bucket name (contains the account ID) |
| `infra/bootstrap/terraform.tfvars` | `terraform.tfvars.example` | Budget alert email |
| `infra/envs/dev/terraform.tfvars` | `terraform.tfvars.example` | Your public IP for the Kubernetes API (`admin_cidrs`) |

### 5.2 Layer 0: bootstrap (once)

```bash
cd infra/bootstrap
terraform init && terraform apply           # local state: the bucket does not exist yet
terraform output state_bucket               # -> put it into ../../backend.hcl
terraform init -backend-config=../../backend.hcl -migrate-state   # move the state into S3
terraform output name_servers               # the 4 Route 53 nameservers
```

**Point the domain at Route 53 (once).** GoDaddy → My Products → `projectomega.shop` → DNS →
Nameservers → Change → *I'll use my own nameservers* → paste the 4 values. Check with
`dig NS projectomega.shop +short`. Propagation takes minutes to 48 hours, and the ACM certificate in
layer 1 waits for it.

### 5.3 Layers 1 to 3

```bash
# Layer 1: VPC, EKS, 2 Spot nodes, ACM certificate (~15 min)
cd infra/envs/dev
echo "admin_cidrs = [\"$(curl -s https://checkip.amazonaws.com)/32\"]" >> terraform.tfvars
terraform init -backend-config=../../../backend.hcl
terraform apply
$(terraform output -raw kubeconfig_command)        # aws eks update-kubeconfig ...
kubectl get nodes -L eks.amazonaws.com/capacityType  # 2 nodes, SPOT

# Layer 2: LB Controller, ExternalDNS, monitoring, alerting (~5 min)
cd ../../../platform/envs/dev
terraform init -backend-config=../../../backend.hcl
terraform apply                                    # needs TF_VAR_slack_webhook_url from .env

# Layer 3: the app and the health check (~1 min)
cd ../../../apps/app-api/terraform
terraform init -backend-config=../../../backend.hcl
terraform apply
```

Order matters: layer 3 creates a `ServiceMonitor`, whose CRD comes with layer 2.

---

## 6. Access and verification

| What | How |
|---|---|
| App | <https://app.projectomega.shop> |
| Health endpoint | <https://app.projectomega.shop/healthz> |
| Grafana | <https://grafana.projectomega.shop>, user `admin`, password: `terraform -chdir=platform/envs/dev output -raw grafana_admin_password` |
| Dashboard | Grafana → Dashboards → **App API (podinfo)** |
| Alerts | Grafana → Alerting → Alert rules → folder `app-api` |
| Health check | AWS console → Route 53 → Health checks, or `aws route53 get-health-check-status --health-check-id $(terraform -chdir=apps/app-api/terraform output -raw health_check_id)` |

Checks run after the last deploy ([full output](docs/screenshots/deploy-evidence-2026-12-21.txt),
[failover tests](docs/screenshots/smoke-test-2026-12-21.txt)):

| Check | Result |
|---|---|
| 2 nodes, `SPOT`, `t3.medium`, one per AZ | ✅ |
| 2 app pods, one per node; PDB allows 1 disruption | ✅ |
| `https://app…` → `200`, `http://app…` → `301` to HTTPS, TLS 1.1 refused | ✅ |
| `https://grafana…` → login page | ✅ |
| Route 53 health check: 16 of 16 observations `Success` | ✅ |
| Pod deleted under traffic: 40 of 40 requests `200` | ✅ |
| Node drained under traffic (Spot interruption drill): 60 of 60 requests `200` | ✅ |

---

## 7. Monitoring and logging

| Source | Collected by | Gives |
|---|---|---|
| podinfo `/metrics` | Prometheus via `ServiceMonitor` (every 15 s) | Request rate by status, request latency histogram |
| kubelet / cAdvisor | Prometheus | Container CPU, memory, throttling, network |
| kube-state-metrics | Prometheus | Pod readiness, restarts, limits and requests, placement |
| node-exporter | Prometheus | Node CPU, memory, disk |
| Pod stdout (JSON) | Alloy → Loki | Application logs, one line per request |

The dashboard [`platform/dashboards/app-api.json`](platform/dashboards/app-api.json) is created by
Terraform as a ConfigMap that Grafana's sidecar loads. Every panel has a description.

| Row | Panels |
|---|---|
| Overview | Ready pods · Requests/s · Error rate (5xx) · p95 server time · CPU vs limit (busiest pod) · Restarts (1h) |
| Traffic | Requests per second by status · Server processing time p50/p95/p99 |
| Resources | CPU per pod with request and limit · Memory per pod with request and limit · CPU throttling · Network in/out · Pods per node |
| Logs | Application logs from Loki, with a search box |

![Dashboard during the load test](docs/screenshots/grafana-dashboard-load-test.jpg)

More: [network, placement and logs](docs/screenshots/grafana-dashboard-network-logs.jpg) ·
[logs panel](docs/screenshots/grafana-logs.jpg). The logs also show the Route 53 and ALB health
checkers calling `/healthz`.

---

## 8. Alerting

```mermaid
flowchart LR
    prom[("Prometheus")] --> rules
    subgraph grafana["Grafana alerting"]
        rules["Rules, every 1 min<br/>High CPU: > 80% of limit for 2 min<br/>High memory: > 80% of limit for 2 min"]
        cp["Contact point slack-alerts"]
        rules -->|"firing / resolved"| cp
    end
    env["TF_VAR_slack_webhook_url<br/>(.env, git-ignored)"] -->|Terraform| secret["Kubernetes Secret<br/>grafana-alerting-slack"]
    secret -.->|sidecar loads| cp
    cp -->|Incoming Webhook| slack(["Slack #alerts"])
```

| Rule | Query (per pod) | Fires when | Why it matters |
|---|---|---|---|
| **High CPU usage** | CPU used ÷ CPU limit × 100 | > 80% for 2 min | The pod is being throttled: latency rises (seen in the load test) |
| **High memory usage** | working-set memory ÷ memory limit × 100 | > 80% for 2 min | At 100% the kernel OOM-kills the pod |

Both rules are in [`platform/values/grafana-alert-rules.yaml`](platform/values/grafana-alert-rules.yaml),
thresholds and duration are module variables. Slack messages say FIRING or RESOLVED, name the pod and
link to Grafana. Notifications repeat every 4 hours while an alert keeps firing.

**How the webhook stays out of git:** it exists only in the git-ignored `.env`. Terraform reads it as
a `sensitive` variable and writes it into a Kubernetes **Secret** (not a ConfigMap). Grafana's
sidecar loads that Secret as the contact point. `gitleaks` runs before every commit and in CI over
the whole history: no leaks found.

**How it was tested** (21 Dec 2026):

- **High CPU:** a 5-minute load of 300 users. Pending at 99% of the limit, Alerting 2 minutes later,
  Normal when the load stopped. [Screenshot](docs/screenshots/alert-high-cpu-history.jpg).
- **High memory:** the app uses ~10% of its memory limit, so the threshold was lowered to 5% in the
  live ConfigMap. Both pods fired after 2 minutes. `terraform apply` then restored 80% (drift
  correction) and the alerts resolved. [Screenshot](docs/screenshots/alert-high-memory-history.jpg).
- **Slack:** both alerts arrived as FIRING and then RESOLVED messages in `#alerts`.
  [Screenshot](docs/screenshots/slack-alerts.jpg). Grafana's delivery status for the contact point:
  last attempt with **no error**.

---

## 9. Domain, TLS and health check

| Record | Type | Created by | Purpose |
|---|---|---|---|
| `projectomega.shop` | NS, SOA | Route 53 | The zone; GoDaddy delegates to these 4 nameservers |
| `_…​.projectomega.shop` | CNAME | Terraform (`infra/modules/dns`) | Proves domain ownership to ACM; stays for automatic renewal |
| `app.projectomega.shop` | A / AAAA alias → ALB | ExternalDNS | The app |
| `grafana.projectomega.shop` | A / AAAA alias → ALB | ExternalDNS | Grafana |
| `a-app…`, `aaaa-app…` | TXT | ExternalDNS | Ownership marker: ExternalDNS only changes records with `owner=eks-platform` |

- **TLS:** one free ACM certificate for `projectomega.shop` and `*.projectomega.shop`, validated by
  DNS, renewed automatically. The ALB uses `ELBSecurityPolicy-TLS13-1-2-2021-06` (TLS 1.2 and 1.3
  only) and redirects HTTP to HTTPS.
- **Alias records, not fixed IPs:** ALB IP addresses change; an alias always answers with the
  current ones.
- **External health check:** Route 53 checkers in 8 regions call
  `https://app.projectomega.shop/healthz` every 30 s. 3 failures in a row mark it unhealthy. It runs
  outside the cluster, so it also catches DNS, certificate and load balancer failures that in-cluster
  monitoring cannot see. Defined in [`apps/app-api/terraform/healthcheck.tf`](apps/app-api/terraform/healthcheck.tf).

---

## 10. Load test

Full report: **[load-test/RESULTS.md](load-test/RESULTS.md)**. k6, `GET /` over the public HTTPS
path, 60 s at each concurrency level.

| VUs | RPS | p95 | p99 | Errors |
|---:|---:|---:|---:|---:|
| 10 | 135 | 77 ms | 84 ms | 0% |
| 50 | 587 | 99 ms | 106 ms | 0% |
| 100 | 1,044 | 112 ms | 136 ms | 0% |
| 200 | **1,325** (peak) | 440 ms | 543 ms | 0% |
| 400 | 1,076 | **1,047 ms** | 1,969 ms | 0.04% |

- **Degradation starts between 100 and 200 concurrent users.** Practical capacity is about
  **1,000 RPS** with p95 near 110 ms. At 400 users throughput falls and p95 passes 1 s.
- **Cause:** the pod **CPU limit** (0.2 cores). The busiest pod was throttled 95% of the time while
  the nodes were only 15–20% busy and memory stayed at ~10%. Time inside the handler stayed under
  5 ms: the extra latency is waiting for CPU.
- **Top improvements:** raise or drop the CPU limit, HPA plus node autoscaling, `least_outstanding_requests`
  on the ALB, test from inside the region.

---

## 11. Security

- **No secrets in git.** Slack webhook in the git-ignored `.env`, Grafana admin password generated by
  Terraform (`random_password`), both stored only as Kubernetes Secrets and in encrypted state.
  `*.tfvars`, `backend.hcl`, state and plans are git-ignored; only `*.example` files are committed.
- **Scanning before commit:** gitleaks and `detect-private-key` in pre-commit.
- **Security pipeline** ([`security.yml`](.github/workflows/security.yml)), on every PR, every push
  to `main` and weekly, because new CVEs appear even when the code does not change:

  | Job | Catches | Fails on |
  |---|---|---|
  | gitleaks | Keys, tokens, webhooks, passwords in **any commit ever** | any finding |
  | Forbidden files | State, tfvars, `.env`, `backend.hcl`, private keys, kubeconfig ever committed; hard-coded AWS account IDs | any finding |
  | Trivy IaC | Insecure Terraform, including the community modules (open security groups, missing encryption, public access); results in the **Security** tab | HIGH, CRITICAL |
  | Trivy image | Known CVEs in the podinfo image the app runs | CRITICAL with a fix |
  | zizmor | Unsafe pipeline: script injection, broad token permissions, leaked credentials, unpinned actions | any finding |

- **Supply chain:** every action pinned to a commit SHA and every scanner image to a digest, so a
  hijacked tag upstream cannot run code here. Jobs get no permissions by default and checkouts do
  not keep the token. Dependabot proposes weekly updates for actions and Terraform providers.
- **No AWS keys in GitHub.** The [`terraform-plan`](.github/workflows/terraform-plan.yml) workflow
  gets 1-hour credentials through **OIDC**: GitHub signs a token for the run, AWS checks it and
  hands out a role defined in [`github-oidc.tf`](infra/bootstrap/github-oidc.tf). The role:
  - may be used only by pull requests of this repo and pushes to `main` (exact `sub` match);
  - is **read-only** (`ReadOnlyAccess`), so it plans and never applies, and cannot even take the
    state lock (plans use `-lock=false`);
  - may read only the bootstrap and infra states: an explicit Deny blocks the platform and app
    states (they hold the Slack webhook and Grafana password), Secrets Manager, KMS decrypt and the
    account's SSM parameters. Verified with the IAM policy simulator.

  Logs of a public repo are public, so the workflow shows only *which* resources would change,
  never their values. Pull requests from forks and from Dependabot receive no repository secrets,
  so the plan is skipped for them; a Dependabot update is planned by the push to `main`.
- **Accepted risks** are listed with reasons in [`.trivyignore.yaml`](.trivyignore.yaml): the
  public EKS endpoint (restricted to the admin IP), node outbound traffic through the NAT, the
  state bucket encrypted with AWS-managed keys instead of a customer-managed KMS key, no S3 access
  logging on that bucket, and the two non-security EKS log streams (scheduler, controllerManager)
  left off. The security streams (audit, api, authenticator) are on.
- **Kubernetes API** reachable publicly **only from `admin_cidrs`** (your IP); a validation rule
  refuses `0.0.0.0/0`. Nodes reach it privately.
- **Network:** nodes and pods in private subnets; only the ALB is public. TLS 1.2+ only.
  VPC Flow Logs record rejected connections (CloudWatch, 7 days) for investigations.
- **IAM least privilege:** the LB Controller and ExternalDNS get their own roles through Pod
  Identity, not the node role. ExternalDNS may change **only this hosted zone**.
- **Access to the cluster** through an EKS access entry for the identity that ran Terraform.
- **State:** S3 bucket encrypted, versioned, public access blocked, TLS-only bucket policy, native
  locking.
- **Grafana** is public but behind a generated admin password, anonymous access off.
- **Cost guard:** a $20 monthly budget emails at 80% of actual spend.

---

## 12. Cost

While running (eu-central-1, live Spot price on 21 Dec 2026): **≈ $0.24/hour, ≈ $5.70/day**.

| Item | $/hour |
|---|---:|
| EKS control plane | 0.100 |
| NAT gateway | 0.052 |
| 2 × t3.medium Spot (on-demand would be ~2.5× more) | 0.039 |
| ALB (shared by app and Grafana) | 0.027 |
| 3 public IPv4 addresses | 0.015 |
| EBS for 2 nodes | 0.005 |

After `destroy`, only bootstrap remains: about $0.50/month for the hosted zone plus cents for S3.

---

## 13. Destroy and cleanup

Destroy in **reverse order**. Each step lets a controller remove what it created before the
controller itself is deleted.

```bash
source .env
terraform -chdir=apps/app-api/terraform destroy   # app + health check; ExternalDNS deletes app.* record
terraform -chdir=platform/envs/dev destroy        # Grafana Ingress -> LB Controller deletes the ALB
aws elbv2 describe-load-balancers --query 'LoadBalancers[].LoadBalancerName'   # must be empty
terraform -chdir=infra/envs/dev destroy           # EKS, nodes, NAT, VPC, certificate
```

- If the platform destroy hangs on `kube-prometheus-stack`, the `Prometheus` object is stuck on a
  finalizer that only the (already deleted) operator can remove. Clear it:
  `kubectl -n monitoring patch prometheus kube-prometheus-stack-prometheus --type=merge -p '{"metadata":{"finalizers":[]}}'`
- If an ALB is still listed after the platform destroy, delete it (and its `k8s-…` security groups)
  before destroying infra, or the VPC deletion fails.
- **Bootstrap stays** between sessions: it holds the state bucket and the hosted zone. When the
  project is finished for good: empty the bucket, `terraform destroy` in `infra/bootstrap`, then
  reset the nameservers in GoDaddy.

---

## 14. Limitations and next steps

| Limitation | Next step |
|---|---|
| Prometheus and Loki use `emptyDir`: data lost on restart | EBS CSI driver + gp3 volumes, or Amazon Managed Prometheus and Loki on S3 |
| Fixed 2 nodes, fixed 2 replicas | Karpenter for Spot nodes, HPA for the app |
| Single NAT gateway | One per AZ for HA |
| CPU limit makes the app throttle early (load test) | Tune requests/limits from the measured profile |
| Alerts cover CPU and memory only | Latency SLO alert, a health-check CloudWatch alarm, pod restart alert |
| `apply` runs from a laptop (CI only plans, bootstrap and infra) | A second OIDC role, allowed only from `main` behind a GitHub environment with manual approval, for apply; plans for platform and app with a read-only EKS access entry |
| Helm releases managed by Terraform | GitOps (Argo CD / Flux) for in-cluster apps |
| Secrets passed through Terraform variables (they end up in state) | External Secrets Operator + AWS Secrets Manager |
| Grafana login is a single admin account | SSO (GitHub / Google OAuth), viewer roles |
| No WAF | AWS WAF on the ALB |
| Public EKS endpoint (admin IP only) | Private endpoint reached through a VPN or SSM |
| Nodes may connect out anywhere (through NAT) | VPC endpoints for AWS services, egress allow-list |
| State bucket uses AWS-managed encryption keys | Customer-managed KMS key with a key policy |
| One environment (`dev`) | `envs/prod` reusing the same modules with its own state |

---

## 15. Troubleshooting

Problems met while building this, and their fixes:

| Symptom | Cause | Fix |
|---|---|---|
| Loki pod `CrashLoopBackOff`: `mkdir /var/loki: read-only file system` | Read-only root filesystem and no volume when persistence is off | `extraVolumes` `emptyDir` mounted at `/var/loki` ([`loki.yaml`](platform/values/loki.yaml)) |
| `cannot re-use a name that is still in use` on re-apply | A failed Helm install is not in Terraform state but still in Helm | `helm -n monitoring uninstall loki`, then apply again |
| Health check fails right after deploy (`NXDomain`) | DNS resolvers cached "not found" from before the record existed (SOA negative TTL) | Wait up to 15 minutes |
| `curl` to the new hostname fails locally, works from other resolvers | Same negative caching on the laptop | Wait, or `curl --resolve` to test |
| Changed alert rules not picked up | Sidecar in init-only mode | `initAlerts: false`: the sidecar watches and calls Grafana's reload API |
| `terraform destroy` of the platform hangs on kube-prometheus-stack | Helm deletes the Prometheus operator before the `Prometheus` object, whose finalizer only the operator clears | Remove the finalizer (command in [section 13](#13-destroy-and-cleanup)) |
| Grafana dashboard panel shows "No data" for errors | No 5xx series exist when there are no errors | `or vector(0)` in the query |
