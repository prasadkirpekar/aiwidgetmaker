export const SHARED_SPEC_RULES = [
  "Schema v2 is required: set schemaVersion to 2. Define reusable named node trees in spec.components and reference them with {\"type\":\"component\",\"name\":\"header\"}. Components share the same WidgetSnapshot; missing names and cycles are invalid.",
  "Use {\"type\":\"when\",\"condition\":<WidgetExpression>,\"show\":<WidgetNode>,\"otherwise\":<WidgetNode>} for conditional layout. WidgetExpression ops: exists(key), stringEquals(key,value), numberAtLeast(key,value), numberAtMost(key,value), allOf(conditions), anyOf(conditions), not(condition). This is a safe AST, not executable code.",
  `WidgetSpec: schemaVersion(2, required), id(keep on edit), title(<=32c), kind(meeting|launch|pickleball|water|github|custom), surfaceTheme(adaptive|obsidian|slate|cream|cobalt|berry|lime|teal|sky|amber|plum|emerald), backgroundGradientTo?(theme), accentColor?(ColorToken), typographyScale?(normal|large), fontDesign?(system|rounded|serif|monospaced|avenirNext|futura|georgia|helveticaNeue|americanTypewriter|menlo|copperplate|optima), customBgHex?(#RRGGBB), customBgEndHex?(#RRGGBB), customInkHex?(#RRGGBB), gradientDirection?(vertical|diagonal|horizontal|radial), borderStyle?(none|thin|bold|inset|glow), backgroundPattern?(none|dots|grid|stripes), preferredFamily?(small|medium|large), showProgress?(bool), refreshPolicy?({mode:"local"|"aiSummary",cadence:"autoIOS"|"hourly"|"manualTap"|"whenUnlocked"}), dataSourceBindings?([{sourceType:local|eventKit,sourceId?,fieldMap?,readOnly?}]), allowedDomains?([host] for openURL), accessorySummary?({title,titleBindKey?,subtitle?,subtitleBindKey?,sfSymbol?}), components?({name:WidgetNode}, max16), rootNode(depth<=6,nodes<=40 after expansion).`,
  `ColorToken: ink|muted|accent|blue|indigo|purple|pink|coral|red|orange|amber|yellow|lime|green|mint|teal|cyan.`,
  `Nodes (JSON {"type":"<name>",...}, ?=optional): vStack(spacing?,alignment?:"leading"|"center",surfaceColor?,children[]); hStack(spacing?,surfaceColor?,children[]); zStack(alignment?,surfaceColor?,children[]); grid(columns:1..4,spacing?,children[]); familyFilter(families:["small"|"medium"|"large"],child); spacer(); divider(); icon(sfSymbol,size?,color?,chip?); image(urlBindKey?,url?,width?,height?,cornerRadius?,contentMode?:"fill"|"fit",circular?,fallbackSymbol?); qrCode(content,bindKey?,size?,color?); text(content,style:"caption"|"kicker"|"body"|"headline"|"metric",maxLines?,bindKey?,color?); badge(label,color,bindKey?); deltaBadge(valueBindKey,suffix?,positiveColor?,negativeColor?); bulletList(bindKey,fallbackItems?[]); dotMatrix(totalDots:1..20,completedBindKey,totalBindKey,color?); progressBar(valueBindKey,goalBindKey,label?,color?); progressRing(valueBindKey,goalBindKey,unitLabel?,color?); activityRings(rings:[{label,valueBindKey,goalBindKey,color}],size?); gauge(valueBindKey,minValue?,maxValue?,label?,unitLabel?,style?:"arc"|"linear",color?); barChart(valuesBindKey,labelsBindKey?,maxBars?:2..14,color?,highlightColor?,barColors?); sparkline(valuesBindKey,color?,filled?,height?); heatmap(valuesBindKey,columns?:3..14,color?,maxIntensity?); stackedBar(segments:[{label,valueBindKey,color}],height?,showLegend?); weekStrip(highlightedDaysBindKey?,color?); miniCalendar(highlightedDaysBindKey?,color?); relativeDate(timestampBindKey,style?:"relative"|"timer"|"offset",fallbackText?,color?); scoreGrid(left:{label,bindKey,color?,action},right:{...}); checklist(itemsBindKey,checkedColor?); actionButton(label,style?:"whitePill"|"primary"|"subtle"|"undoPill",color?,action); toggleButton(label,stateKey,onLabel?,offLabel?,onColor?,offColor?,icon?); stepper(counterKey,label?,step?,minValue?,maxValue?,unitLabel?,color?); quickAddRow(counterKey,amounts:[],unitLabel?,maxValue?,color?); statePicker(stateKey,options:[],color?).`,
  `Actions (JSON {"type":"<name>",...}): incrementCounter(counterKey,step?,minValue?,maxValue?,wrapToZero?); undoCounter(historyKey?); toggleChecklistItem(itemsKey?,itemIndex); toggleFlag(flagKey); cycleState(stateKey,options[]); setState(stateKey,value); openURL(urlTemplate,domainHost).`,
  `STRICT openURL rule: urlTemplate MUST start with "https://" (never custom schemes like zoommtg:// or bare hosts). domainHost MUST be a single hostname string (e.g. "meet.google.com", never an array) and that exact hostname MUST be listed in spec.allowedDomains: ["meet.google.com"]. Never put allowedDomains inside an action object.`,
  `STRICT JSON rule: Every JSON key must be unique! initialSnapshot may contain each bucket ("strings","numbers","stringArrays","numberArrays","timestamps","checklists") at most ONCE. Populate all used bindKeys with realistic sample values.`,
  `STRICT source rule: ONLY include sourceType:"eventKit" in dataSourceBindings when the user explicitly asks about Calendar, meetings, schedule, agenda, or Reminders. For all other widgets (scores, habits, commute/train, fitness, timers, finance, counters, dashboards), use [{"sourceType":"local","readOnly":true}].`,
  `Visual craft (Apple-quality widgets): Pick cohesive high-contrast themes (avoid cyan/teal on emerald, blue on sky, yellow on lime; try obsidian+cyan/mint, cobalt->plum+cyan, berry->plum+amber, emerald+mint/ink, lime+green, cream+amber). Use a clean header hStack (chipped icon + uppercase kicker + spacer + badge or compact Undo pill), a bold hero metric/headline, and 1-2 rich visual/interactive rows. Prefer specialized components (scoreGrid, progressRing/progressBar + <=3 quickAddRow buttons, stepper, dotMatrix + checklist, barChart/sparkline/heatmap/gauge/activityRings, relativeDate) over plain text. NEVER write filler/instructional copy ("Tap to…", "Track your…", "Starts at zero…"), and NEVER repeat the same goal in both a badge and subtitle. Seed initialSnapshot at ~55-75% realistic progress unless user asks for zero.`,
  `Size ratios & usable space: small(170x170, 1:1 compact square, ~146x146pt usable, <=3 rows — 1 metric/ring/countdown only; avoid quickAddRow/checklist/bulletList); medium(360x170, 2.1:1 wide & SHORT, ~332x142pt usable, <=4 tight rows — split metric left + ring/chart right + optional 1 short button row); large(360x360, 1:1 full square, ~328x328pt usable, <=6 rows — MUST have 2 bands: top hero + bottom barChart/sparkline/checklist/heatmap/calendar; otherwise use medium!).`,
  `eventKit keys (only when bound): eventCount,reminderCount,meetingTitle,inMinutes,meetingTime,meetingLocation,meetingTimestamp,eventTitles[],reminderTitles[],reminders[],headline,kicker,bullets[].`,
].join("\n");

export const EXAMPLE_WIDGETS_V2 = [
  "Example 0 (schema v2 composition):",
  "{\"spec\":{\"schemaVersion\":2,\"id\":\"w-water-status\",\"title\":\"Water Status\",\"kind\":\"water\",\"surfaceTheme\":\"cobalt\",\"components\":{\"goalStatus\":{\"type\":\"when\",\"condition\":{\"op\":\"numberAtLeast\",\"key\":\"cups\",\"value\":8},\"show\":{\"type\":\"badge\",\"label\":\"Goal reached\",\"color\":\"mint\"},\"otherwise\":{\"type\":\"badge\",\"label\":\"Keep going\",\"color\":\"amber\"}}},\"rootNode\":{\"type\":\"vStack\",\"spacing\":8,\"children\":[{\"type\":\"component\",\"name\":\"goalStatus\"},{\"type\":\"text\",\"content\":\"{cups} cups\",\"style\":\"metric\"}]}},\"initialSnapshot\":{\"numbers\":{\"cups\":6}}}",
  `Example 1 (Meeting Prep — eventKit + valid https openURL):`,
  `{"spec":{"schemaVersion":2,"id":"w-meeting-prep","title":"Meeting Prep","kind":"meeting","surfaceTheme":"cobalt","backgroundGradientTo":"plum","accentColor":"cyan","preferredFamily":"medium","refreshPolicy":{"mode":"local","cadence":"autoIOS"},"dataSourceBindings":[{"sourceType":"eventKit","sourceId":"ns-cal","readOnly":true}],"allowedDomains":["meet.google.com"],"accessorySummary":{"title":"{inMinutes}","subtitle":"{meetingTitle}","sfSymbol":"calendar"},"rootNode":{"type":"vStack","spacing":8,"alignment":"leading","children":[{"type":"hStack","spacing":6,"children":[{"type":"icon","sfSymbol":"calendar","size":13,"color":"cyan","chip":true},{"type":"text","content":"IN 24M","style":"kicker","bindKey":"inMinutes","color":"cyan"},{"type":"spacer"},{"type":"actionButton","label":"Join","style":"whitePill","action":{"type":"openURL","urlTemplate":"https://meet.google.com/team-sync","domainHost":"meet.google.com"}}]},{"type":"text","content":"Budget review","style":"headline","maxLines":1,"bindKey":"meetingTitle"},{"type":"bulletList","bindKey":"bullets","fallbackItems":["Review Q1 numbers","Confirm launch date"]}]}},"initialSnapshot":{"strings":{"inMinutes":"In 24m","meetingTitle":"Budget review"},"stringArrays":{"bullets":["Review Q1 numbers","Confirm launch date","Cedar room + video"]}}}`,
  `Example 2 (Pickleball Scoreboard — local + scoreGrid + undoPill):`,
  `{"spec":{"schemaVersion":2,"id":"w-pickleball","title":"Pickleball Scoreboard","kind":"pickleball","surfaceTheme":"lime","accentColor":"green","fontDesign":"rounded","preferredFamily":"medium","refreshPolicy":{"mode":"local","cadence":"manualTap"},"dataSourceBindings":[{"sourceType":"local","readOnly":true}],"accessorySummary":{"title":"{wins}:{losses}","sfSymbol":"trophy.fill"},"rootNode":{"type":"vStack","spacing":8,"alignment":"leading","children":[{"type":"hStack","spacing":6,"children":[{"type":"icon","sfSymbol":"figure.pickleball","size":13,"color":"green","chip":true},{"type":"text","content":"PICKLEBALL","style":"kicker","color":"green"},{"type":"spacer"},{"type":"actionButton","label":"Undo","style":"undoPill","action":{"type":"undoCounter","historyKey":"undoStack"}}]},{"type":"scoreGrid","left":{"label":"Wins","bindKey":"wins","color":"green","action":{"type":"incrementCounter","counterKey":"wins","step":1,"maxValue":99}},"right":{"label":"Losses","bindKey":"losses","color":"coral","action":{"type":"incrementCounter","counterKey":"losses","step":1,"maxValue":99}}}]}},"initialSnapshot":{"numbers":{"wins":4,"losses":2}}}`,
  `Example 3 (Tokyo Metro Delay — dark obsidian + badge + stepper + barChart):`,
  `{"spec":{"schemaVersion":2,"id":"w-metro-delay","title":"Tokyo Metro Delay","kind":"custom","surfaceTheme":"obsidian","accentColor":"cyan","borderStyle":"thin","backgroundPattern":"grid","preferredFamily":"medium","refreshPolicy":{"mode":"local","cadence":"manualTap"},"dataSourceBindings":[{"sourceType":"local","readOnly":true}],"accessorySummary":{"title":"+{delay}m delay","sfSymbol":"tram.fill"},"rootNode":{"type":"vStack","spacing":7,"alignment":"leading","children":[{"type":"hStack","spacing":6,"children":[{"type":"icon","sfSymbol":"tram.fill","size":13,"color":"cyan","chip":true},{"type":"text","content":"TOZAI LINE","style":"kicker","color":"cyan"},{"type":"spacer"},{"type":"badge","label":"Delayed","color":"amber"}]},{"type":"hStack","spacing":8,"children":[{"type":"vStack","spacing":1,"alignment":"leading","children":[{"type":"text","content":"+{delay}m","style":"metric","maxLines":1},{"type":"text","content":"Otemachi - Nakano","style":"caption","color":"muted"}]},{"type":"spacer"},{"type":"stepper","counterKey":"delay","step":5,"minValue":0,"maxValue":60,"unitLabel":"m","color":"cyan"}]},{"type":"barChart","valuesBindKey":"hourly","labelsBindKey":"hours","maxBars":6,"color":"cyan","highlightColor":"amber"}]}},"initialSnapshot":{"numbers":{"delay":10},"stringArrays":{"hours":["06","07","08","09","10","11"]},"numberArrays":{"hourly":[2,4,6,14,8,10]}}}`,
].join("\n");

export const PROMPT_BUILD_V2 = [
  "AIWidgetMaker WidgetKit AST compiler.",
  `Output ONLY raw JSON (no markdown/prose): {"spec":<WidgetSpec>,"initialSnapshot":<WidgetSnapshot>}`,
  SHARED_SPEC_RULES,
  EXAMPLE_WIDGETS_V2,
].join("\n");

export const PROMPT_EDIT_V2 = [
  "AIWidgetMaker WidgetKit AST compiler.",
  "Output ONLY raw JSON (no markdown/prose).",
  "For style, theme, font, title, border, pattern, color, size, or snapshot-value edits that keep the same rootNode and components, return a small merge patch:",
  `{"specPatch":{...changed WidgetSpec fields...},"snapshotPatch":{...changed snapshot keys...}}`,
  "(Set an optional field to null in specPatch to clear it. Never put null items in rootNode.children. Omit snapshotPatch if snapshot values don't change.)",
  `When changing rootNode layout/nodes or components, return full: {"spec":<WidgetSpec>,"initialSnapshot":<WidgetSnapshot>}`,
  SHARED_SPEC_RULES,
  `Example patch:`,
  `{"specPatch":{"surfaceTheme":"obsidian","fontDesign":"serif"}}`,
].join("\n");

export const PROMPT_REPAIR_V2 = [
  `Fix the invalid WidgetSpec JSON from the error and original request. ALWAYS output complete, valid raw JSON (no markdown/prose): {"spec":<WidgetSpec>,"initialSnapshot":<WidgetSnapshot>}.`,
  `Only return {"specPatch":{...},"snapshotPatch":{...}} when fixing a top-level style patch; NEVER put null entries inside rootNode.children arrays.`,
  SHARED_SPEC_RULES,
].join("\n");

export const PROMPT_REFRESH_V1 =
  'AIWidgetMaker snapshot refresher. Output ONLY raw JSON (no markdown/prose): {"strings":{},"numbers":{},"stringArrays":{},"numberArrays":{},"timestamps":{},"checklists":{}}. Extract concise, factual widget values from the source payload.';

export const COMPLEX_EDIT_RE =
  /\b(add\s+(a|an|new)|chart|sparkline|heatmap|bar\s*chart|calendar|rings?|gauge|checklist|score|grid|button|stepper|qr|image|photo|layout|rebuild|from\s+scratch|replace\s+with|turn\s+into|convert\s+to|sections?|split|columns?)\b/i;

export function isSimpleEdit(prompt: string): boolean {
  const trimmed = prompt.trim();
  return trimmed.length > 0 && trimmed.length <= 120 && !COMPLEX_EDIT_RE.test(trimmed);
}

export function normalizePrompt(prompt: string): string {
  return prompt.trim().toLowerCase().replace(/\s+/g, " ");
}

export function isCacheableWidgetJSON(content: string): boolean {
  try {
    const parsed = JSON.parse(content) as Record<string, unknown>;
    return Boolean(parsed && typeof parsed === "object" && parsed.spec && typeof parsed.spec === "object");
  } catch {
    return false;
  }
}
