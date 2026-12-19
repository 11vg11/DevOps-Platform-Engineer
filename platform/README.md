# platform: layer 2, cluster add-ons

Everything the app relies on inside the cluster, installed with `helm_release`. Covers assignment
tasks **3** (monitoring and logging), **4** (alerts to Slack) and the ingress part of **5**.

```text
platform/
+-- modules/
|   +-- aws-lb-controller/  Pod Identity role + helm_release: Ingress -> ALB
|   +-- external-dns/       Pod Identity role + helm_release: Route 53 record for the Ingress host
|   +-- monitoring/         helm_release kube-prometheus-stack, loki, alloy + dashboard ConfigMap
|   +-- alerting/           monitoring namespace + Slack webhook Secret
+-- values/                 Helm values (our settings only; charts are upstream and pinned)
|   +-- kube-prometheus-stack.yaml
|   +-- grafana-alerting.yaml   Slack contact point, policy, CPU and memory alert rules
|   +-- loki.yaml
|   +-- alloy.yaml
+-- dashboards/
|   +-- app-api.json        Grafana dashboard, provisioned by Terraform
+-- envs/
    +-- dev/                The root you apply. Reads infra outputs from remote state
                            state key: platform/dev.tfstate
```

| Component | Status |
| --- | --- |
| AWS Load Balancer Controller | ⏳ |
| ExternalDNS | ⏳ |
| Prometheus + Grafana | ⏳ |
| Loki + Alloy | ⏳ |
| Dashboard | ⏳ |
| Alerts to Slack | ⏳ |
