# load-test: task 6

```text
load-test/
+-- k6/step.js      One step: N virtual users for a fixed time, GET /, thresholds p95<500ms, errors<1%
+-- run.sh          Runs step.js at 10, 25, 50, 100, 200, 400 VUs and prints the results table
+-- results/        k6 summary (JSON) and output (log) of each step
+-- RESULTS.md      Results, degradation point, what Grafana showed, improvements
```

```bash
brew install k6        # or see https://grafana.com/docs/k6/latest/set-up/install-k6/
./load-test/run.sh     # ~8 minutes against https://app.projectomega.shop
```

Results and analysis: **[RESULTS.md](RESULTS.md)**.
