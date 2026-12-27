import { check, sleep } from "k6";
import http from "k6/http";
import { Rate } from "k6/metrics";

const origin = (__ENV.BASE_URL || "").replace(/\/$/, "");
if (!/^https?:\/\/[^\s/?#@]+$/.test(origin)) {
  throw new Error("BASE_URL debe ser el origen HTTP o HTTPS de la instancia de prueba.");
}

const phases = {
  smoke: { vus: 1, duration: "10s" },
  baseline: { vus: 5, duration: "30s" },
  load: { vus: 40, duration: "40s" },
  stress: { vus: 220, duration: "45s" },
  recovery: { vus: 5, duration: "30s" },
};
const phase = __ENV.PHASE || "smoke";
if (!Object.hasOwn(phases, phase)) throw new Error("Fase de carga desconocida.");

const errors5xx = new Rate("http_5xx");
const networkErrors = new Rate("network_errors");
export const options = {
  scenarios: {
    [phase]: { executor: "constant-vus", ...phases[phase], gracefulStop: "12s" },
  },
  discardResponseBodies: true,
  maxRedirects: 0,
  summaryTrendStats: ["avg", "med", "p(95)", "p(99)", "max"],
  thresholds: phase === "stress" ? {} : { checks: ["rate>0.98"], http_5xx: ["rate<0.02"] },
};

function send(method, path, name, extra = {}) {
  const response = http.request(method, `${origin}${path}`, null, {
    ...extra,
    timeout: "5s",
    tags: { name },
  });
  errors5xx.add(response.status >= 500 && response.status < 600);
  networkErrors.add(response.status === 0);
  return response;
}

export default function listenerSession() {
  sleep(0.25 + (__VU % 20) / 100);
  check(send("GET", "/", "/"), { "página de la radio disponible": (r) => r.status === 200 });
  const admission = send("POST", "/api/listeners", "/api/listeners", { responseType: "text" });
  if (!check(admission, { "sesión de escucha creada": (r) => r.status === 201 })) {
    sleep(2);
    return;
  }
  const listener = admission.json("listener_id");
  if (!check(listener, { "sesión con identificador válido": (id) => /^[a-f0-9-]{36}$/.test(id) })) {
    return;
  }
  const path = `/api/listeners/${listener}`;

  try {
    for (let poll = 0; poll < 6; poll++) {
      const state = send("GET", "/api/state", "/api/state", { responseType: "text" });
      if (check(state, { "estado de la radio disponible": (r) => r.status === 200 })) {
        const track = state.json("current_track_id");
        if (Number.isSafeInteger(track) && track > 0) {
          const audio = send("GET", `/api/audio/${track}?listener=${listener}`, "/api/audio/:track", {
            headers: { Range: "bytes=0-4095" },
          });
          check(audio, { "audio de demostración por rango": (r) =>
            r.status === 206 && (r.headers["Content-Type"] || "").startsWith("audio/wav") });
        }
      }
      sleep(1);
    }
    check(send("POST", `${path}/heartbeat`, "/api/listeners/:id/heartbeat"), {
      "sesión de escucha renovada": (r) => r.status === 200,
    });
  } finally {
    check(send("POST", `${path}/leave`, "/api/listeners/:id/leave"), {
      "sesión de escucha cerrada": (r) => r.status === 200,
    });
  }
}

export function handleSummary(data) {
  const metrics = {};
  for (const name of ["http_reqs", "http_req_duration", "http_req_failed", "http_5xx", "network_errors", "checks"]) {
    if (data.metrics[name]) metrics[name] = data.metrics[name].values;
  }
  return {
    [__ENV.REPORT_PATH || `resultado-${phase}.json`]: `${JSON.stringify({ phase, ...phases[phase], metrics }, null, 2)}\n`,
    stdout: `${phase}: ${metrics.http_reqs?.count ?? 0} peticiones\n`,
  };
}
