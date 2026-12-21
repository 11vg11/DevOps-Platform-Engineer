# Evidence

Captured on the live cluster on 21 December 2026.

| File | Task | Shows |
|---|---|---|
| `task1-nodes.txt` | 1 | 2 EKS nodes, Ready, capacity type SPOT, t3.medium, in 2 AZs (Kubernetes 1.37) |
| `smoke-test-2026-12-21.txt` | 1, 2, 5 | HTTPS, HTTP redirect, certificate, health check, pod-delete and node-drain tests with 0 failed requests |
| `deploy-evidence-2026-12-21.txt` | 1–5 | Nodes, app pods and PDB, monitoring pods, ingresses, health check 16/16 Success, alert rules and Slack delivery status |
| `grafana-dashboard-load-test.jpg` | 3, 6 | Dashboard during the load test: RPS, CPU at the limit, throttling, memory |
| `grafana-dashboard-network-logs.jpg` | 3 | Network, pods per node, application logs |
| `grafana-logs.jpg` | 3 | Application logs from Loki, one line per request |
| `alert-high-cpu-history.jpg` | 4 | High CPU usage: Pending → Alerting → Normal |
| `alert-high-memory-history.jpg` | 4 | High memory usage on both pods: Pending → Alerting → Normal |
| `slack-alerts.jpg` | 4 | The Slack `#alerts` channel: High memory and High CPU, each FIRING then RESOLVED |
