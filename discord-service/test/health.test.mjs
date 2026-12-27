import assert from "node:assert/strict";
import { once } from "node:events";
import test from "node:test";
import { createHealthServer } from "../dist/health.js";

test("health requires both the Discord gateway and the radio API", async (t) => {
  let gateway = true;
  let radio = true;
  const server = createHealthServer(
    () => gateway,
    async () => {
      if (!radio) throw new Error("radio unavailable");
    },
  ).listen(0, "127.0.0.1");
  t.after(() => new Promise((resolve) => server.close(resolve)));
  await once(server, "listening");
  const url = `http://127.0.0.1:${server.address().port}/health`;

  for (const [gatewayReady, radioReady, status] of [
    [true, true, 200],
    [false, true, 503],
    [true, false, 503],
  ]) {
    gateway = gatewayReady;
    radio = radioReady;
    const response = await fetch(url);
    assert.equal(response.status, status);
    assert.deepEqual(await response.json(), {
      status: status === 200 ? "ok" : "unavailable",
      gateway: gateway ? "available" : "unavailable",
      radio: radio ? "available" : "unavailable",
    });
  }
});
