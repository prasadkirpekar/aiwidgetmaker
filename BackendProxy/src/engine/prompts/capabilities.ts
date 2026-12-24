import { BUILTIN_SOURCE_MANIFESTS } from "../../sources/manifests";
import type { Capabilities } from "../schema";

/**
 * Generates the capability-aware prompt section strictly from the device's
 * reported capabilities and built-in manifests.
 */
export function buildCapabilitiesPromptBlock(capabilities?: Capabilities): string {
  const platform = capabilities?.platform ?? "ios";
  const availableBuiltins: string[] = [];

  if (capabilities) {
    for (const manifest of BUILTIN_SOURCE_MANIFESTS) {
      if (!manifest.platforms.includes(platform)) continue;
      const status = capabilities.sources[manifest.kind];
      if (!status || status === "denied" || status === "unavailable") continue;
      const fields = manifest.fields.map((f) => `${f.name}:${f.type}`).join(", ");
      const writes =
        manifest.writes.length > 0
          ? ` | writes: ${manifest.writes.map((w) => w.name).join(", ")}`
          : "";
      availableBuiltins.push(
        `- kind="${manifest.kind}" (status=${status}, runsOn=${manifest.runsOn}) | fields: [${fields}]${writes}`
      );
    }
  }

  const customSources = (capabilities?.custom ?? []).map((c) => {
    const fields = c.fields.map((f) => `${f.name}:${f.type}`).join(", ");
    const writes =
      (c.writes?.length ?? 0) > 0
        ? ` | writes: ${c.writes!.map((w) => w.name).join(", ")}`
        : "";
    return `- kind="${c.id}" (custom ${c.kind}, name="${c.name}") | fields: [${fields}]${writes}`;
  });

  const lines = [
    `Live Data Capabilities (platform=${platform}):`,
    availableBuiltins.length > 0
      ? `Available built-in sources:\n${availableBuiltins.join("\n")}`
      : `Available built-in sources: NONE`,
    customSources.length > 0
      ? `Available user custom sources (use custom source id as SourceDecl.kind):\n${customSources.join("\n")}`
      : `Available user custom sources: NONE`,
    ``,
    `Strict capability & honesty rules:`,
    `- Bind "calendar" or "reminders" ONLY when the user explicitly asks about calendar, meetings, schedule, agenda, events, or reminders AND it is listed above.`,
    `- When binding a source, declare it in spec.sources with an instance id, then bind state entries with from:{source:"<instanceId>",field:"<exactFieldName>"} using the EXACT field type listed above.`,
    `- For custom sources with writes, invoke them ONLY via action {"type":"confirmWrite","source":"<instanceId>","write":"<exactWriteName>"}.`,
    `- NEVER invent source kinds or field names not listed above.`,
    `- NEVER add a refresh action ({"type":"refresh"}) when spec.sources is empty.`,
    `- If the user asks for live external data that is NOT available above (e.g. train/transit delays without a custom transit source, live stock prices, sports scores, flight status, or a denied/unavailable source): set spec.sources to [], design an honest interactive manual tracker (stepper, quickAddRow, toggleButton, statePicker, or checklist), and set top-level "notice" to a friendly 1-sentence note explaining live data isn't connected yet and how to log updates manually (or connect a custom REST/MCP source).`,
    `- When no unavailable live data was requested, set "notice": null.`,
  ];

  return lines.join("\n");
}
