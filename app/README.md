# app: podinfo

[podinfo](https://github.com/stefanprodan/podinfo): a small Go web app with Prometheus
`/metrics`, `/healthz`, `/readyz` and JSON logs. Deployed by Terraform with `helm_release`
from the upstream chart, together with everything needed to *run* it: its dashboard,
its alert rules and the external health check of its public domain.
Needs [`platform/terraform`](../platform/terraform) to be applied first.

Covers assignment tasks **2 (deployment via helm_release)**, **3 (dashboard)**, **4 (CPU / memory alerts)**
and **5 (public domain + external health check)**.

## Status

| Part | Implemented | Verified |
| --- | --- | --- |
| podinfo via `helm_release` (2 replicas, spread over both nodes) | ⏳ | — |
| HTTPS Ingress `app.<domain>` (ALB + ACM, HTTP → HTTPS) | ⏳ | — |
| ServiceMonitor (metrics scraped) | ⏳ | — |
| Grafana dashboard | ⏳ | — |
| Alerts: high CPU, high memory → Slack | ⏳ | — |
| Route 53 health check + CloudWatch alarm | ⏳ | — |

## Layout

```text
app/
+-- terraform/                    Terraform root
|   +-- terraform.tf              Required versions
|   +-- backend.tf                S3 backend
|   +-- providers.tf              aws (+ us-east-1 alias for health-check metrics), helm, kubernetes
|   +-- data.tf                   Reads infra/cluster outputs
|   +-- app.tf                    helm_release: podinfo
|   +-- observability.tf          Dashboard + alert rules as labelled ConfigMaps (picked up by Grafana)
|   +-- healthcheck.tf            Route 53 health check, CloudWatch alarm, SNS email
|   +-- variables.tf              Inputs
|   +-- outputs.tf                App URL, health check ID
|   +-- terraform.tfvars.example  Example inputs
+-- helm/
|   +-- values.yaml               Our values for the podinfo chart: replicas, resources, Ingress
+-- observability/
    +-- dashboard.json            Grafana dashboard: CPU, memory, RPS, latency, errors, restarts, logs
    +-- alert-rules.yaml          High CPU, high memory (links to docs/runbooks)
```

To replace podinfo with our own app later: add `src/`, a `Dockerfile` and a `chart/` here.
