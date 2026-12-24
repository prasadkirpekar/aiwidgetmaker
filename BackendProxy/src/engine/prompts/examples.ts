import { VALID_FIXTURES } from "../export/fixtures";
import type { DesignBrief, Spec } from "../schema";

type GoldenExample = {
  label: string;
  envelope: {
    designBrief: DesignBrief;
    notice: string | null;
    spec: Spec;
  };
};

function findFixture(id: string): Spec {
  const found = VALID_FIXTURES.find((f) => f.id === id);
  if (!found) throw new Error(`Missing fixture ${id} for golden prompt examples`);
  return found.spec;
}

export const GOLDEN_EXAMPLES_V2: GoldenExample[] = [
  {
    label: "Honest manual transit tracker (heroMetric + notice + derived status + stepper + surface:null)",
    envelope: {
      designBrief: {
        palette: "Cobalt-to-plum diagonal gradient with crisp white ink and amber transit accent",
        voice: "geometric",
        hero: "Delay minutes metric with live On time / Delayed badge",
        interaction: "Log delay minutes with +/- stepper",
      },
      notice:
        "Live Tozai line data isn't connected yet — log delays manually with the stepper or connect a custom REST/ODPT source.",
      spec: findFixture("01-tozai-manual"),
    },
  },
  {
    label: "Hydration tracker (splitRing + derived remaining/statusText + quickAddRow + undo)",
    envelope: {
      designBrief: {
        palette: "Emerald-to-teal gradient with white ink and mint ring",
        voice: "rounded",
        hero: "1250 ml metric paired beside 82pt mint progressRing",
        interaction: "Quick-add +250/+500 ml with Undo pill",
      },
      notice: null,
      spec: findFixture("02-hydration-splitring"),
    },
  },
  {
    label: "Espresso dial-in lab (stack shell with ONLY slots.primary + single inner surface:amber bento + stepper + statePicker)",
    envelope: {
      designBrief: {
        palette: "Espresso charcoal gradient with ONE amber frosted inner bento card and mint picker",
        voice: "mono",
        hero: "Live 1:2 dose-to-yield ratio beside dose stepper and taste picker",
        interaction: "Adjust dose with stepper and tap taste profile",
      },
      notice: null,
      spec: findFixture("06-espresso-stack"),
    },
  },
];

export function formatGoldenExamples(): string {
  return GOLDEN_EXAMPLES_V2.map(
    (ex, idx) => `Example ${idx + 1} (${ex.label}):\n${JSON.stringify(ex.envelope)}`
  ).join("\n\n");
}
