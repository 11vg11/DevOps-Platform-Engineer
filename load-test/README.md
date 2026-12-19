# load-test: k6

Covers assignment task **6**. Two scenarios answer two different questions:

| Script | Model | Question |
| --- | --- | --- |
| `scripts/ramping-vus.js` | Closed: N virtual users | How many concurrent users before latency or errors degrade? |
| `scripts/arrival-rate.js` | Open: fixed requests per second | What RPS can it sustain, and where is the knee? |

```text
load-test/
+-- scripts/      k6 scripts
+-- results/      summary.json + HTML report per run (raw output is git-ignored)
```

Analysis: [`../docs/load-test-report.md`](../docs).
