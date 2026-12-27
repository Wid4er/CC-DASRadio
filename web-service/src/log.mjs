export function log(level, event, details = {}) {
  const record = JSON.stringify({
    timestamp: new Date().toISOString(),
    level,
    service: "web-service",
    event,
    ...details,
  });
  (level === "error" ? process.stderr : process.stdout).write(`${record}\n`);
}
