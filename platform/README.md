# platform: shared in-cluster services

What every application on the cluster relies on, deployed by Terraform with `helm_release`:
traffic in (AWS Load Balancer Controller, ExternalDNS), metrics (Prometheus, Grafana),
logs (Loki, Alloy) and the alert delivery channel (Grafana → Slack).
Needs [`infra/terraform/cluster`](../infra/terraform/cluster) to be applied first.

Covers assignment tasks **3 (monitoring & logging)**, **4 (alert delivery to Slack)** and the
ingress part of **5 (AWS Load Balancer Controller)**.

## Status

| Part | Implemented | Verified |
| --- | --- | --- |
| AWS Load Balancer Controller | ⏳ | — |
| ExternalDNS | ⏳ | — |
| kube-prometheus-stack (Prometheus + Grafana) | ⏳ | — |
| Loki + Alloy | ⏳ | — |
| Slack contact point + notification policy | ⏳ | — |

## Layout

```text
platform/
+-- terraform/                    Terraform root
|   +-- terraform.tf              Required versions (aws, helm, kubernetes)
|   +-- backend.tf                S3 backend
|   +-- providers.tf              aws, helm, kubernetes (exec auth to EKS)
|   +-- data.tf                   Reads infra/cluster outputs (terraform_remote_state)
|   +-- ingress.tf                helm_release: aws-load-balancer-controller, external-dns
|   +-- monitoring.tf             helm_release: kube-prometheus-stack
|   +-- logging.tf                helm_release: loki, alloy
|   +-- alerting.tf               Slack webhook Secret + Grafana contact point / policy
|   +-- variables.tf              Inputs (chart versions, Slack webhook: sensitive)
|   +-- outputs.tf                Grafana access info
|   +-- terraform.tfvars.example  Example inputs
+-- addons/                       Upstream charts: OUR values only (one folder per chart)
|   +-- aws-load-balancer-controller/values.yaml
|   +-- external-dns/values.yaml
|   +-- kube-prometheus-stack/values.yaml
|   +-- loki/values.yaml
|   +-- alloy/values.yaml
+-- alerting/                     Grafana provisioning shared by all apps
    +-- contact-points.yaml       Slack (webhook read from an env var, never in Git)
    +-- policies.yaml             Routing, grouping, repeat interval
```

Rule of thumb: the platform provides the *tools*; each app brings its own dashboards and alert rules.
