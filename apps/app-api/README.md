# apps/app-api: layer 3, the application

[podinfo](https://github.com/stefanprodan/podinfo), a small Go web app made for Kubernetes demos:
`/healthz`, `/readyz`, Prometheus `/metrics` and JSON logs. Deployed with `helm_release`.
Covers assignment task **2** and the public domain and health check of task **5**.

```text
apps/app-api/
+-- terraform/          The root you apply: helm_release podinfo + Route 53 health check
|                       state key: apps/app-api/dev.tfstate
+-- values/
    +-- dev.yaml        Replicas, resources, ServiceMonitor, ALB Ingress (host + certificate)
```

The health check lives here, not in `infra`, because it checks the app: created any earlier,
it would report "unhealthy" until the app exists.

| Component | Status |
| --- | --- |
| podinfo via helm_release | ⏳ |
| HTTPS on the public domain | ⏳ |
| Route 53 health check | ⏳ |
