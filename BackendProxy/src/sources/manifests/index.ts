import calendar from "./calendar.json";
import reminders from "./reminders.json";
import health from "./health.json";
import weather from "./weather.json";
import type { SourceManifest } from "../../engine/schema";

export const BUILTIN_SOURCE_MANIFESTS: SourceManifest[] = [
  calendar as SourceManifest,
  reminders as SourceManifest,
  health as SourceManifest,
  weather as SourceManifest,
];

export const BUILTIN_MANIFEST_BY_KIND = new Map<string, SourceManifest>(
  BUILTIN_SOURCE_MANIFESTS.map((m) => [m.kind, m])
);
