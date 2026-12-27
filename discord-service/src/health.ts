import { createServer } from "node:http";

export function createHealthServer(
  gatewayReady: () => boolean,
  checkRadio: () => Promise<void>,
) {
  return createServer(async (request, response) => {
    if (request.method !== "GET" || request.url !== "/health") {
      response.writeHead(404).end();
      return;
    }

    let radio = "available";
    try {
      await checkRadio();
    } catch {
      radio = "unavailable";
    }
    const gateway = gatewayReady() ? "available" : "unavailable";
    const ready = gateway === "available" && radio === "available";
    response.writeHead(ready ? 200 : 503, {
      "Content-Type": "application/json; charset=utf-8",
    });
    response.end(
      JSON.stringify({ status: ready ? "ok" : "unavailable", gateway, radio }),
    );
  });
}
