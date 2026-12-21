# apps/app-api: layer 3, the application

[podinfo](https://github.com/stefanprodan/podinfo), a small Go web app made for Kubernetes demos:
`/healthz`, `/readyz`, Prometheus `/metrics` and JSON logs. Deployed with `helm_release`. Covers
assignment task **2** and the public domain and health check of task **5**.

```text
apps/app-api/
+-- terraform/          Layer 3 root: helm_release podinfo + Route 53 health check
|                       State key: apps/app-api/dev.tfstate
+-- values/
    +-- podinfo.yaml    Replicas, resources, ALB Ingress, spread rule, PDB, ServiceMonitor
```

| Setting | Value | Why |
|---|---|---|
| Replicas | 2 | One per Spot node: survives losing a node |
| Topology spread | max skew 1 per node, soft | Found in testing: after a drain both pods ended on one node |
| PodDisruptionBudget | max 1 unavailable | Drains and upgrades take one pod at a time |
| Resources | request 100m / 64Mi, limit 200m / 128Mi | Small on purpose; the CPU limit is what the load test saturates |
| Ingress | `alb`, internet-facing, `target-type: ip`, HTTPS only, group `eks-platform` | Shares one ALB with Grafana |
| ServiceMonitor | every 15 s | Request rate and latency in Prometheus |
| Log level | debug | One JSON line per request reaches Loki |

The health check lives here, not in `infra`, because it checks the app: created earlier, it would
report unhealthy until the app exists.

```bash
terraform init -backend-config=../../../backend.hcl && terraform apply
terraform output app_url
```
