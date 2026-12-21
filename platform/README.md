# platform: layer 2, cluster add-ons

Everything the app relies on inside the cluster, installed with `helm_release`. Covers assignment
tasks **3** (monitoring and logging), **4** (alerts to Slack) and the ingress part of **5**.

```text
platform/
+-- modules/
|   +-- aws-lb-controller/  Pod Identity role + chart: Ingress -> ALB
|   +-- external-dns/       Pod Identity role (this zone only) + chart: Ingress host -> Route 53 record
|   +-- monitoring/         namespace, Grafana admin Secret, kube-prometheus-stack, loki, alloy,
|   |                       one ConfigMap per dashboard in dashboards/
|   +-- alerting/           Secret with the Slack contact point, ConfigMap with the alert rules
+-- values/
|   +-- aws-load-balancer-controller.yaml, external-dns.yaml
|   +-- kube-prometheus-stack.yaml   Prometheus, Grafana (ingress, sidecars, Loki datasource)
|   +-- loki.yaml                    single binary, filesystem storage, 48 h retention
|   +-- alloy.yaml                   pod logs through the Kubernetes API -> Loki
|   +-- grafana-contact-point.yaml   Slack contact point + notification policy (rendered into a Secret)
|   +-- grafana-alert-rules.yaml     High CPU and High memory rules (rendered into a ConfigMap)
+-- dashboards/
|   +-- app-api.json        "App API (podinfo)" dashboard, 18 panels
+-- envs/
    +-- dev/                Layer 2 root. State key: platform/dev.tfstate
```

| Chart | Version | Namespace |
|---|---|---|
| aws-load-balancer-controller | 3.8.0 | kube-system |
| external-dns | 1.24.0 | external-dns |
| kube-prometheus-stack | 96.9.1 | monitoring |
| loki | 7.7.0 | monitoring |
| alloy | 1.17.0 | monitoring |

Apply needs the Slack webhook in the environment: `source ../../../.env` from this folder (sets
`TF_VAR_slack_webhook_url`). The Grafana password: `terraform output -raw grafana_admin_password`.

Grafana loads dashboards (label `grafana_dashboard=1`) and alerting files (label `grafana_alert=1`)
from ConfigMaps and Secrets through its sidecars, live, without a restart.
