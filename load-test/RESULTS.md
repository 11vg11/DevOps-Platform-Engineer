# Load test results (task 6)

**Short answer:** with its default configuration (2 replicas, 0.2 CPU limit each), the app serves
about **1,000 requests/s with a p95 under 120 ms**. Throughput peaks at **≈1,300 requests/s around
200 concurrent users**. Past that, latency climbs steeply and throughput *drops*. The limit is the
**pod CPU limit**, not the nodes, memory or the network.

Run on 21 December 2026 against `https://app.projectomega.shop` (the real public path: Route 53 →
ALB → pods).

## Test setup

| | |
|---|---|
| Tool | [k6](https://k6.io) v2.4.0 |
| Script | [`k6/step.js`](k6/step.js), runner [`run.sh`](run.sh) |
| Request | `GET /` (podinfo's main JSON endpoint), HTTPS, keep-alive |
| Model | **Closed model, constant concurrency.** Each virtual user (VU) sends a request, waits for the answer, sends the next. No think time |
| Steps | 10 → 25 → 50 → 100 → 200 → 400 VUs, **60 s each**, 20 s pause between steps |
| "Healthy" line | p95 < 500 ms **and** errors < 1% (k6 thresholds) |
| Client | One laptop over the public internet. Network round trip to eu-central-1 ≈ 70 ms, which is the floor of every latency below |
| App config | podinfo 7.0.0, 2 replicas (one per Spot node), CPU request 100m / **limit 200m**, memory 64Mi / 128Mi |

Run it yourself:

```bash
./load-test/run.sh                         # all steps, ~8 minutes
LEVELS="10 50" DURATION=30s ./load-test/run.sh
```

## Results

| Concurrency (VUs) | Requests | RPS | Avg | p50 | p95 | p99 | Errors | Healthy |
|---:|---:|---:|---:|---:|---:|---:|---:|:---:|
| 10 | 8,087 | 135 | 74 ms | 73 ms | 77 ms | 84 ms | 0.00% | yes |
| 25 | 20,481 | 341 | 73 ms | 72 ms | 75 ms | 84 ms | 0.00% | yes |
| 50 | 35,291 | 587 | 85 ms | 84 ms | 99 ms | 106 ms | 0.00% | yes |
| 100 | 62,754 | **1,044** | 95 ms | 94 ms | 112 ms | 136 ms | 0.00% | yes |
| 200 | 79,734 | **1,325** | 149 ms | 116 ms | 440 ms | 543 ms | 0.00% | yes (barely) |
| 400 | 74,946 | 1,076 | 314 ms | 120 ms | **1,047 ms** | **1,969 ms** | 0.04% | **no** |

Raw k6 summaries: [`results/`](results).

```text
RPS        135 ▏ 341 ▎ 587 ▌ 1044 █ 1325 █▎ 1076 █        ← peaks at 200 VUs, then falls
p95 (ms)    77 ▏  75 ▏  99 ▏  112 ▏  440 ▌  1047 █▎      ← flat, then a cliff
VUs         10    25    50    100    200    400
```

## Where performance starts to degrade

- **Up to 100 VUs: linear.** Doubling the users roughly doubles RPS, and p95 stays within 40 ms
  of the network floor.
- **Between 100 and 200 VUs: the knee.** RPS grows only 27% for 2× the users. p95 jumps from
  112 ms to 440 ms: requests are now **waiting**, not being served faster.
- **At 400 VUs: overload.** RPS *falls* to 1,076, p95 passes 1 s, the slowest requests hit the 10 s
  client timeout (29 of 74,946, 0.04%). More users only make the queue longer.

**Practical capacity:** about **1,000 RPS** at this configuration, keeping p95 under ~150 ms.
Peak is about 1,300 RPS, but only with a much worse tail.

## What the cluster showed (Grafana, same time window)

![Dashboard during the load test](../docs/screenshots/grafana-dashboard-load-test.jpg)

| Signal | Observed | Meaning |
|---|---|---|
| Pod CPU vs limit | Up to **82%** on average, flat at the 0.2-core limit at peak | The pod uses all the CPU it is allowed |
| CPU throttling | Up to **95–98%** of periods on the busiest pod | The kernel pauses the container every 100 ms period: requests wait for CPU |
| Server processing time (podinfo histogram) | **< 5 ms** all the time | Time *inside* the handler never changed. The extra latency is waiting for CPU and queueing |
| Memory vs limit | 9–12%, flat | Not memory bound |
| Node CPU | 15–20% | The nodes had plenty of spare CPU: the **limit**, not the hardware, is the bottleneck |
| HTTP status | 100% `200` on the server side | The 29 client errors were timeouts, not app errors |
| Load split | One pod 82% CPU / 95% throttled, the other ~60% / under 10% | Uneven. Likely because k6 reuses keep-alive connections and the ALB balances per connection's node; worth checking with ALB target metrics |

The **High CPU usage** alert fired during a sustained follow-up run (300 VUs for 5 minutes):
*Pending* at 99% of the limit, *Alerting* 2 minutes later, back to *Normal* when the load stopped.
See [`../docs/screenshots/alert-high-cpu-history.jpg`](../docs/screenshots/alert-high-cpu-history.jpg).

## Improvements, by impact

1. **Give the app more CPU.** Raise the limit (or keep a request and drop the CPU limit, so
   throttling stops while the scheduler still reserves capacity). Nodes are at 20%, so this is free
   capacity today.
2. **Scale out with an HPA on CPU** (for example 2 → 6 replicas at 70% of the request), plus
   **Karpenter / Cluster Autoscaler** so new pods get new Spot nodes when the 2 nodes fill up.
3. **Spread load evenly.** Set the ALB target group to `least_outstanding_requests` instead of
   round robin. Uneven load means one pod throttles while the other has headroom.
4. **Protect the tail.** Shorter client and ALB timeouts plus a retry budget, so a saturated pod
   fails fast instead of holding requests for 10 s.
5. **Test closer to the cluster.** Run k6 from an EC2 instance or in-cluster job in the same region
   (or k6 Cloud), to remove the 70 ms network floor and the single-laptop client limit
   (connection setup time grew at 400 VUs).
6. **Add an SLO alert on latency** (p95 from the ALB `TargetResponseTime` metric or a blackbox
   probe). CPU alerts say *why*, a latency alert says *users are affected*.
