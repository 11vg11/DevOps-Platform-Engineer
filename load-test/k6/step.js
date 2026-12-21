// k6 load test: ONE step at a fixed concurrency.
//
// run.sh calls this once per concurrency level (10, 25, 50 ... VUs), so
// every level gets its own clean summary: RPS, latency, error rate.
//
// Each virtual user (VU) loops: request -> wait for the answer -> request.
// No sleep: this measures how much the app can serve, not a user's pace.
//
//   VUS=50 DURATION=60s BASE_URL=https://app.projectomega.shop k6 run step.js
import http from "k6/http";
import { check } from "k6";

const BASE_URL = __ENV.BASE_URL || "https://app.projectomega.shop";

export const options = {
  scenarios: {
    step: {
      executor: "constant-vus",
      vus: Number(__ENV.VUS || 10),
      duration: __ENV.DURATION || "60s",
    },
  },
  // Pass/fail line for the report: "healthy" = p95 under 500 ms and
  // fewer than 1% errors. k6 marks the step failed when crossed.
  thresholds: {
    http_req_failed: ["rate<0.01"],
    http_req_duration: ["p(95)<500"],
  },
  summaryTrendStats: ["avg", "min", "med", "p(90)", "p(95)", "p(99)", "max"],
  // Keep connections open, like a browser would.
  noConnectionReuse: false,
};

export default function () {
  // GET / : podinfo's main endpoint (JSON with host, version, runtime).
  const res = http.get(`${BASE_URL}/`, { timeout: "10s" });
  check(res, { "status is 200": (r) => r.status === 200 });
}
