# EKS Platform: Terraform · Helm · Observability · Alerting

> A DevOps / Platform Engineer assignment. An Amazon EKS cluster on Spot nodes, an application deployed with Helm through Terraform, metrics + logs in Grafana, Slack alerts, public HTTPS on a custom domain with an external health check, and a load test.

**Status:** 🚧 In progress. See [ROADMAP.md](ROADMAP.md) for the plan.

---

## Table of contents
1. [Architecture at a glance](#1-architecture-at-a-glance)
2. [How a request flows](#2-how-a-request-flows)
3. [Observability flow](#3-observability-flow)
4. [Alerting flow](#4-alerting-flow)
5. [Terraform structure & deploy order](#5-terraform-structure--deploy-order)
6. [Repository layout](#6-repository-layout)
7. [Tech stack](#7-tech-stack)
8. [Prerequisites](#8-prerequisites)
9. [Deploy](#9-deploy)
10. [Access & verification](#10-access--verification)
11. [Load test](#11-load-test)
12. [Security](#12-security)
13. [Destroy / cleanup](#13-destroy--cleanup)
14. [Limitations & next steps](#14-limitations--next-steps)
15. [Timeline](#15-timeline)

---

## 1. Architecture at a glance

```mermaid
flowchart TB
    user(["👤 User / k6 load test"])
    slack(["💬 Slack"])

    subgraph aws["☁️ AWS Account (eu-central-1)"]
        r53["Route 53<br/>app.projectomega.shop"]
        hc["Route 53 Health Check<br/>GET /healthz"]
        acm["ACM Certificate<br/>(TLS)"]
        s3state[("S3<br/>Terraform state")]

        subgraph vpc["VPC 10.0.0.0/16 (2 AZs)"]
            subgraph pub["Public subnets"]
                alb["Application Load Balancer<br/>(created by LBC)"]
                nat["NAT Gateway"]
            end

            subgraph priv["Private subnets"]
                subgraph eks["EKS Cluster"]
                    subgraph ng["Managed Node Group: 2 × Spot (t3a/t3.medium)"]
                        subgraph nsApp["ns: app"]
                            app["podinfo<br/>2 replicas"]
                        end
                        subgraph nsMon["ns: monitoring"]
                            prom["Prometheus"]
                            graf["Grafana"]
                            loki["Loki"]
                            alloy["Alloy<br/>(DaemonSet)"]
                        end
                        subgraph nsSys["ns: kube-system"]
                            lbc["AWS Load Balancer<br/>Controller"]
                        end
                    end
                end
            end
        end
    end

    user -->|HTTPS| r53 --> alb
    acm -.attached.-> alb
    alb -->|target-type: ip| app
    lbc -.manages.-> alb
    hc -.probes.-> r53
    prom -->|scrape /metrics| app
    alloy -->|tail pod logs| app
    alloy --> loki
    graf --> prom
    graf --> loki
    graf -->|alerts| slack
    priv -.egress.-> nat
```

**In plain words:**
- **Terraform** creates everything. The infrastructure layer uses the official `terraform-aws-modules/eks` module, and the Kubernetes workloads use `helm_release`.
- **2 Spot nodes** run all workloads, which keeps the cost low.
- **The AWS Load Balancer Controller** watches the `Ingress` and creates a public **ALB** with TLS from **ACM**.
- **Route 53** points the domain at the ALB, and a **Route 53 Health Check** monitors it from outside AWS's network.
- **Prometheus** collects metrics, **Alloy → Loki** collects logs, and **Grafana** shows both and sends **alerts to Slack**.

---

## 2. How a request flows

```mermaid
sequenceDiagram
    autonumber
    actor U as User
    participant DNS as Route 53
    participant ALB as ALB (HTTPS :443)
    participant P as podinfo Pod
    participant PR as Prometheus

    U->>DNS: resolve app.projectomega.shop
    DNS-->>U: ALB alias (A record)
    U->>ALB: HTTPS GET /
    ALB->>ALB: TLS termination (ACM cert)
    ALB->>P: HTTP :9898 (pod IP directly)
    P-->>ALB: 200 OK (JSON)
    ALB-->>U: 200 OK
    Note over P,PR: Every 30s Prometheus scrapes /metrics<br/>(request count, latency histogram)
    PR->>P: GET /metrics
```

---

## 3. Observability flow

```mermaid
flowchart LR
    subgraph sources["Data sources"]
        app["podinfo<br/>/metrics"]
        cadv["kubelet / cAdvisor<br/>(container CPU & memory)"]
        ksm["kube-state-metrics<br/>(pods, restarts, replicas)"]
        ne["node-exporter<br/>(node CPU, mem, disk)"]
        logs["Container stdout/stderr<br/>/var/log/pods"]
    end

    subgraph collect["Collection"]
        prom["Prometheus"]
        alloy["Grafana Alloy"]
    end

    subgraph store["Storage"]
        tsdb[("Prometheus TSDB<br/>retention 2d")]
        loki[("Loki")]
    end

    subgraph view["Visualization"]
        dash["📊 Grafana Dashboard<br/>CPU · Memory · RPS · Latency<br/>Errors · Restarts · Logs"]
    end

    app & cadv & ksm & ne --> prom --> tsdb --> dash
    logs --> alloy --> loki --> dash
```

**Dashboard panels:**

| Panel | Source | Example query |
|---|---|---|
| CPU usage vs limit | cAdvisor | `sum(rate(container_cpu_usage_seconds_total{namespace="app"}[2m])) by (pod)` |
| Memory usage vs limit | cAdvisor | `sum(container_memory_working_set_bytes{namespace="app"}) by (pod)` |
| Requests per second | podinfo | `sum(rate(http_request_duration_seconds_count[1m]))` |
| Latency p95 | podinfo | `histogram_quantile(0.95, sum(rate(http_request_duration_seconds_bucket[5m])) by (le))` |
| Error rate (5xx) | podinfo | `sum(rate(http_request_duration_seconds_count{status=~"5.."}[1m]))` |
| Pod restarts | kube-state-metrics | `increase(kube_pod_container_status_restarts_total{namespace="app"}[1h])` |
| Application logs | Loki | `{namespace="app"}` |

---

## 4. Alerting flow

```mermaid
flowchart LR
    prom[("Prometheus")] --> rules

    subgraph graf["Grafana Alerting"]
        rules["Alert rules<br/>① High CPU > 80% of limit for 2m<br/>② High Memory > 80% of limit for 2m"]
        cp["Contact point: Slack"]
        rules -->|Firing / Resolved| cp
    end

    secret["🔒 K8s Secret<br/>slack-webhook-url"] -.env var.-> cp
    tfvar["TF_VAR_slack_webhook_url<br/>(never committed)"] -.Terraform creates.-> secret
    cp -->|Incoming Webhook| slack(["💬 #alerts channel"])

    hc["Route 53 Health Check"] --> cw["CloudWatch Alarm"] --> sns["SNS Topic"] --> email(["📧 Email / Slack"])
```

There are two independent alerting paths:
- **Inside the cluster (Grafana):** resource alerts (CPU/memory) for the application.
- **Outside the cluster (Route 53 + CloudWatch):** "the site is down" alerts. These still fire when the cluster itself is broken.

---

## 5. Terraform structure & deploy order

The infrastructure is split into **separate Terraform root stacks**. The Kubernetes/Helm providers need a cluster that already exists. If you put them in the same stack that creates the cluster, `plan`/`destroy` becomes fragile.

```mermaid
flowchart TB
    b["<b>terraform/bootstrap</b><br/>S3 bucket for remote state<br/>Route 53 hosted zone projectomega.shop<br/>(run once, long-lived)"]
    i["<b>terraform/01-infra</b><br/>VPC · EKS · Spot node group<br/>IAM roles (IRSA) · ACM · Route 53 zone/records<br/>Route 53 health check · CloudWatch alarm"]
    p["<b>terraform/02-platform</b><br/>helm_release ×N:<br/>aws-load-balancer-controller<br/>kube-prometheus-stack · loki · alloy<br/>podinfo (+ Ingress)<br/>Grafana dashboards & alert rules"]

    b -->|"① apply"| i -->|"② apply (reads 01-infra outputs<br/>via terraform_remote_state)"| p
    p -.->|"destroy ①"| i -.->|"destroy ②"| b

    style b fill:#eef,stroke:#88a
    style i fill:#efe,stroke:#8a8
    style p fill:#fee,stroke:#a88
```

| Stack | Creates | Main modules / resources |
|---|---|---|
| `bootstrap` | State bucket + DNS zone | `aws_s3_bucket` (versioning, encryption, public access block), `aws_route53_zone` |
| `01-infra` | Network + cluster + DNS | `terraform-aws-modules/vpc/aws`, `terraform-aws-modules/eks/aws`, `iam-role-for-service-accounts-eks`, `aws_acm_certificate`, `aws_route53_record`, `aws_route53_health_check` |
| `02-platform` | Everything inside Kubernetes | `helm_release` (LBC, kube-prometheus-stack, loki, alloy, podinfo), `kubernetes_secret`, `kubernetes_config_map` (dashboards) |

---

## 6. Repository layout

```
.
├── README.md                     ← you are here
├── ROADMAP.md                    ← day-by-day plan
├── .gitignore                    ← *.tfstate, *.tfvars, .terraform/, .env
├── .pre-commit-config.yaml       ← terraform fmt/validate, tflint, gitleaks
│
├── terraform/
│   ├── bootstrap/                ← S3 state bucket + Route 53 hosted zone
│   │   ├── main.tf
│   │   └── outputs.tf
│   ├── 01-infra/                 ← VPC, EKS, IAM, ACM, Route 53, health check
│   │   ├── backend.tf
│   │   ├── providers.tf
│   │   ├── vpc.tf
│   │   ├── eks.tf
│   │   ├── iam.tf
│   │   ├── dns.tf
│   │   ├── healthcheck.tf
│   │   ├── variables.tf
│   │   ├── outputs.tf
│   │   └── terraform.tfvars.example
│   └── 02-platform/              ← everything deployed with helm_release
│       ├── backend.tf
│       ├── providers.tf          ← helm + kubernetes providers (exec auth)
│       ├── lb-controller.tf
│       ├── monitoring.tf
│       ├── logging.tf
│       ├── app.tf
│       ├── alerting.tf
│       ├── variables.tf
│       └── terraform.tfvars.example
│
├── helm-values/                  ← one values file per chart
│   ├── aws-load-balancer-controller.yaml
│   ├── kube-prometheus-stack.yaml
│   ├── loki.yaml
│   ├── alloy.yaml
│   └── podinfo.yaml
│
├── dashboards/
│   └── podinfo-overview.json     ← Grafana dashboard (provisioned)
├── alerting/
│   ├── rules.yaml                ← High CPU / High Memory
│   └── contact-points.yaml       ← Slack (webhook from env var)
│
├── load-test/
│   ├── k6-script.js
│   └── results/
│
└── docs/
    ├── load-test-report.md
    └── screenshots/
```

```mermaid
mindmap
  root((Repository))
    terraform
      bootstrap
        S3 state
      01-infra
        VPC
        EKS + Spot nodes
        IAM / IRSA
        ACM + Route 53
        Health check
      02-platform
        LB Controller
        Monitoring
        Logging
        App
        Alerting
    helm-values
    dashboards
    alerting
    load-test
    docs
```

---

## 7. Tech stack

| Layer | Tool | Why |
|---|---|---|
| IaC | Terraform ≥ 1.10 | Required. Native S3 state locking |
| Cluster | Amazon EKS (module v20+) | Required |
| Compute | Managed node group, **2 × Spot** `t3a.medium`/`t3.medium` | Smallest type that fits app + monitoring (2 vCPU / 4 GiB). Several types → better Spot availability |
| Packaging | Helm via `helm_release` | Required |
| App | [podinfo](https://github.com/stefanprodan/podinfo) | Tiny Go app with `/metrics`, `/healthz`, `/readyz`, structured logs |
| Ingress | AWS Load Balancer Controller → ALB | Required |
| TLS / DNS | ACM + Route 53 | Managed certificates, alias records |
| Metrics | kube-prometheus-stack | Prometheus + Grafana + exporters in one chart |
| Logs | Loki + Grafana Alloy | Native in Grafana. Alloy replaces the deprecated Promtail |
| Alerts | Grafana Alerting → Slack | Required |
| Uptime | Route 53 Health Check + CloudWatch | External check from multiple regions |
| Load test | k6 | Scriptable, clear metrics output |

---

## 8. Prerequisites

- AWS account + IAM permissions to create VPC/EKS/IAM/Route 53/ACM
- Domain **`projectomega.shop`** (registered at GoDaddy) with nameservers delegated to Route 53 (see [Domain setup](#domain-setup-godaddy--route-53))
- A Slack workspace with an **Incoming Webhook** URL
- Local tools:

| Tool | Version |
|---|---|
| terraform | ≥ 1.10 |
| aws CLI | v2 |
| kubectl | ≈ cluster version |
| helm | ≥ 3.14 |
| k6 | latest |

---

### Domain setup (GoDaddy → Route 53)

GoDaddy stays the **registrar** (it owns the registration). **Route 53** serves the DNS, so Terraform can manage records, ACM validation and the health check.

```mermaid
sequenceDiagram
    autonumber
    participant TF as Terraform (bootstrap)
    participant R53 as Route 53
    participant GD as GoDaddy
    participant TLD as .shop registry
    TF->>R53: create hosted zone projectomega.shop
    R53-->>TF: 4 nameservers (ns-xxx.awsdns-xx.*)
    Note over GD: manual step, once
    GD->>TLD: set custom nameservers → Route 53 NS
    TLD-->>GD: delegation active (minutes … 48h)
    Note over R53: from now on, every record<br/>(app.projectomega.shop, ACM validation)<br/>is managed by Terraform
```

```bash
cd terraform/bootstrap && terraform apply
terraform output name_servers          # copy these 4 values
```

1. GoDaddy → **My Products** → `projectomega.shop` → **DNS** → **Nameservers** → **Change** → *"I'll use my own nameservers"*.
2. Paste the 4 Route 53 nameservers and save.
3. Check it: `dig NS projectomega.shop +short` should list the `awsdns` servers.

> ⚠️ The hosted zone is kept in `bootstrap` on purpose. Each time a zone is recreated, Route 53 gives it **new** nameservers, and GoDaddy would need to be updated again.

| Hostname | Points to | Purpose |
|---|---|---|
| `app.projectomega.shop` | ALB (alias A record) | Public application |
| `_xxxx.projectomega.shop` | ACM (CNAME) | Certificate DNS validation |


---

## 9. Deploy

```bash
# 0. Credentials and secrets (never commit these)
export AWS_PROFILE=my-profile
export TF_VAR_slack_webhook_url="https://hooks.slack.com/services/XXX/YYY/ZZZ"
export TF_VAR_grafana_admin_password="$(openssl rand -base64 18)"

# 1. Remote state bucket (one time)
cd terraform/bootstrap && terraform init && terraform apply

# 2. Network + cluster + DNS
cd ../01-infra
cp terraform.tfvars.example terraform.tfvars   # set domain, region
terraform init && terraform apply
aws eks update-kubeconfig --name <cluster-name> --region <region>
kubectl get nodes -L eks.amazonaws.com/capacityType   # expect 2 × SPOT

# 3. Everything inside the cluster
cd ../02-platform
terraform init && terraform apply
```

---

## 10. Access & verification

| What | How |
|---|---|
| Application | `https://app.projectomega.shop` |
| Health endpoint | `https://app.projectomega.shop/healthz` |
| Grafana | `kubectl -n monitoring port-forward svc/kube-prometheus-stack-grafana 3000:80` → http://localhost:3000 |
| Health check status | AWS Console → Route 53 → Health checks |
| Test an alert | `curl https://app.projectomega.shop/stress/cpu` *(or run the k6 test)* → watch Slack |

---

## 11. Load test

```mermaid
xychart-beta
    title "k6 ramp-up stages (virtual users)"
    x-axis ["0-2m", "2-4m", "4-6m", "6-8m", "8-10m", "10-12m"]
    y-axis "VUs" 0 --> 450
    line [10, 50, 100, 200, 400, 0]
```

Results will be filled in after the test runs. See [`docs/load-test-report.md`](docs/load-test-report.md).

| Metric | Value |
|---|---|
| Tool / config | k6, staged ramp-up 10 → 400 VUs |
| Total requests | _TBD_ |
| Peak RPS | _TBD_ |
| Latency avg / p95 / p99 | _TBD_ |
| Error rate | _TBD_ |
| Degradation point | _TBD_ |

---

## 12. Security

- No secrets in Git. The Slack webhook and Grafana password come from `TF_VAR_*` env vars → K8s Secrets. `*.tfvars` is git-ignored, and only `*.tfvars.example` is committed.
- `gitleaks` runs in pre-commit.
- Sensitive Terraform variables are marked `sensitive = true`.
- Nodes run in **private subnets**. Only the ALB is public.
- The Load Balancer Controller uses **IRSA** (least-privilege IAM role for its service account), not node IAM.
- Grafana is **not exposed publicly** (port-forward only).
- The S3 state bucket is encrypted and versioned, and public access is blocked.

---

## 13. Destroy / cleanup

```mermaid
flowchart LR
    a["terraform destroy<br/>02-platform"] --> b{"ALB & target groups<br/>gone?"}
    b -- yes --> c["terraform destroy<br/>01-infra"]
    b -- no --> w["wait / delete Ingress<br/>check EC2 → Load Balancers"] --> b
    c --> d["terraform destroy<br/>bootstrap<br/>(empty the bucket first)"]
```

```bash
cd terraform/02-platform && terraform destroy
aws elbv2 describe-load-balancers --query 'LoadBalancers[].LoadBalancerName'  # should be empty
cd ../01-infra && terraform destroy
cd ../bootstrap && terraform destroy
```

> ℹ️ Destroy `bootstrap` only when the project is fully finished. It holds the state bucket and the `projectomega.shop` hosted zone. After that, reset the nameservers in GoDaddy to the defaults.

> ⚠️ Destroy `02-platform` **first**. The ALB is created by the controller, not by Terraform. If the cluster is deleted first, the ALB and its security groups are left behind and block the VPC deletion.

---

## 14. Limitations & next steps

| Limitation | Next step |
|---|---|
| Single NAT gateway (not HA) | One NAT per AZ |
| Fixed 2 nodes, no autoscaling | Karpenter / Cluster Autoscaler + HPA |
| Prometheus/Loki on local storage, short retention | Amazon Managed Prometheus, or Loki on S3 |
| Manual `terraform apply` | GitHub Actions with OIDC → plan on PR, apply on merge |
| Helm releases managed by Terraform | GitOps with Argo CD |
| Secrets passed via env vars | External Secrets Operator + AWS Secrets Manager |
| No WAF | AWS WAF on the ALB |

---

## 15. Timeline

```mermaid
gantt
    title 7-day delivery plan
    dateFormat  YYYY-MM-DD
    axisFormat  Day %d
    section Infrastructure
    Repo, state, VPC, EKS (Spot)     :d1, 2026-12-16, 1d
    LB Controller + app (Helm)       :d2, after d1, 1d
    Domain, TLS, health check        :d3, after d2, 1d
    section Observability
    Prometheus, Loki, dashboard      :d4, after d3, 1d
    Alerts to Slack                  :d5, after d4, 1d
    section Validation & Docs
    k6 load test + report            :d6, after d5, 1d
    README, diagram, cleanup         :d7, after d6, 1d
```
