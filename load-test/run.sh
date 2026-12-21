#!/usr/bin/env bash
# ------------------------------------------------------------------
# run.sh: run k6/step.js at rising concurrency and build a results table.
#
#   ./load-test/run.sh                       # default levels
#   LEVELS="10 50" DURATION=30s ./load-test/run.sh
#
# Writes one k6 summary per level to load-test/results/ and prints a
# Markdown table (copied into load-test/RESULTS.md).
# ------------------------------------------------------------------
set -euo pipefail

cd "$(dirname "$0")"
BASE_URL="${BASE_URL:-https://app.projectomega.shop}"
LEVELS="${LEVELS:-10 25 50 100 200 400}"
DURATION="${DURATION:-60s}"
PAUSE="${PAUSE:-20}" # seconds between steps, so each one starts from idle
mkdir -p results

for vus in $LEVELS; do
  echo "== ${vus} VUs for ${DURATION} =="
  # k6 exits non-zero when a threshold is crossed: that is a result, not an error.
  k6 run --quiet --no-color \
    -e BASE_URL="$BASE_URL" -e VUS="$vus" -e DURATION="$DURATION" \
    --summary-export "results/step-${vus}vus.json" \
    k6/step.js > "results/step-${vus}vus.log" 2>&1 || true
  sleep "$PAUSE"
done

# One row per level, read from the k6 summaries.
python3 - "$LEVELS" <<'PY'
import json, sys
print("| Concurrency (VUs) | Requests | RPS | Avg | p50 | p95 | p99 | Errors | Healthy (p95<500ms, err<1%) |")
print("|---:|---:|---:|---:|---:|---:|---:|---:|:---:|")
for vus in sys.argv[1].split():
    m = json.load(open(f"results/step-{vus}vus.json"))["metrics"]
    d, r, f = m["http_req_duration"], m["http_reqs"], m["http_req_failed"]
    ok = d["p(95)"] < 500 and f["value"] < 0.01
    print(f"| {vus} | {r['count']:,} | {r['rate']:.0f} | {d['avg']:.0f} ms | {d['med']:.0f} ms "
          f"| {d['p(95)']:.0f} ms | {d['p(99)']:.0f} ms | {100*f['value']:.2f}% | {'yes' if ok else 'NO'} |")
PY
