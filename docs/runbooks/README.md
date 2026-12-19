# Runbooks

One page per alert: what it means, how to confirm it, how to fix it.
Every alert rule has a `runbook_url` annotation that points here.

| Alert | Source | Runbook |
| --- | --- | --- |
| High CPU usage | Grafana (app) | _added with the alert rules_ |
| High memory usage | Grafana (app) | _added with the alert rules_ |
| App down | Route 53 health check → CloudWatch | _added with the health check_ |
