export function log(level: "info" | "error", event: string) {
  const record = JSON.stringify({
    timestamp: new Date().toISOString(),
    level,
    service: "discord-service",
    event,
  });
  (level === "error" ? process.stderr : process.stdout).write(`${record}\n`);
}
