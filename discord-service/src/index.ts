import { Client, Events, GatewayIntentBits } from "discord.js";
import { ensureGlobalRadioCommand } from "./command-registration.js";
import { readConfig } from "./config.js";
import { createHealthServer } from "./health.js";
import { log } from "./log.js";
import { handleNow } from "./now.js";
import { RadioClient } from "./radio-client.js";
import { SharedRadio } from "./shared-radio.js";
import { handleVoice } from "./voice-commands.js";
import { VoiceOutput } from "./voice-output.js";

async function main() {
  const config = readConfig();
  const radio = new RadioClient(config.apiUrl, config.serviceToken);
  const output = new VoiceOutput();
  const voice = new SharedRadio(radio, config.stationId, output);
  const client = new Client({
    intents: [GatewayIntentBits.Guilds, GatewayIntentBits.GuildVoiceStates],
  });
  let closing = false;
  const health = createHealthServer(
    () => !closing && client.isReady(),
    () => radio.health(),
  );
  await new Promise<void>((resolve, reject) => {
    health.once("error", reject).listen(8081, "127.0.0.1", resolve);
  });
  const timer = setInterval(() => {
    void voice.tick();
  }, 250);
  timer.unref();

  client.once(Events.ClientReady, (ready) => {
    log("info", "gateway_ready");
    void ensureGlobalRadioCommand(ready.rest, ready.application.id)
      .then(() => log("info", "commands_ready"))
      .catch(() => log("error", "command_registration_failed"));
  });
  client.on(Events.InteractionCreate, async (interaction) => {
    if (
      !interaction.isChatInputCommand() ||
      interaction.commandName !== "radio"
    )
      return;
    if (!interaction.inGuild()) return;
    try {
      if (interaction.options.getSubcommand() === "now")
        await handleNow(
          interaction,
          { playback: (id) => radio.live(id) },
          config.stationId,
        );
      else if (["start", "stop"].includes(interaction.options.getSubcommand()))
        await handleVoice(interaction, voice, output);
    } catch {
      log("error", "interaction_failed");
    }
  });
  client.on(Events.Error, () => log("error", "gateway_error"));
  for (const signal of ["SIGINT", "SIGTERM"] as const) {
    process.once(signal, () => {
      if (closing) return;
      closing = true;
      health.close();
      clearInterval(timer);
      const deadline = setTimeout(() => process.exit(1), 25000);
      deadline.unref();
      void voice.close().finally(() => {
        client.destroy();
        process.exit(0);
      });
    });
  }
  try {
    await client.login(config.discordToken);
  } catch (error) {
    health.close();
    clearInterval(timer);
    await voice.close();
    client.destroy();
    throw error;
  }
}

main().catch(() => {
  log("error", "startup_failed");
  process.exitCode = 1;
});
