import { z } from "zod";
import { KeySchema, RefreshCadenceSchema, StateTypeSchema } from "./tokens";

export const SourceParamValueSchema = z
  .object({
    name: z.string().min(1).max(40).describe("Parameter name."),
    value: z
      .union([z.string().max(160), z.number().finite(), z.boolean()])
      .describe("Parameter value."),
  })
  .describe("Named source parameter entry.");

export const SourceDeclSchema = z
  .object({
    id: KeySchema.describe("Unique source instance ID referenced by state.from.source."),
    kind: z
      .string()
      .min(1)
      .max(48)
      .describe("Manifest kind (e.g. 'calendar', 'weather') or custom source ID from capabilities.custom."),
    params: z.array(SourceParamValueSchema).max(8).optional().describe("Optional source parameters."),
    refresh: RefreshCadenceSchema.optional().describe("Best-effort refresh cadence."),
  })
  .describe("Live data source attached to this widget.");

export const SourceManifestParamSchema = z.object({
  name: z.string().min(1).max(40),
  type: z.enum(["text", "number", "flag"]),
  required: z.boolean().optional(),
  default: z.union([z.string(), z.number(), z.boolean()]).optional(),
});

export const SourceManifestFieldSchema = z.object({
  name: z.string().min(1).max(64),
  type: StateTypeSchema,
});

export const SourceManifestWriteSchema = z.object({
  name: z.string().min(1).max(64),
  description: z.string().min(1).max(200),
});

export const SourceManifestSchema = z
  .object({
    kind: z.string().min(1).max(48),
    version: z.number().int().min(1),
    title: z.string().min(1).max(64),
    runsOn: z.enum(["device", "server"]),
    platforms: z.array(z.enum(["ios", "android"])).min(1),
    permission: z.string().min(1).max(64),
    params: z.array(SourceManifestParamSchema),
    fields: z.array(SourceManifestFieldSchema),
    refresh: z.object({
      min: RefreshCadenceSchema,
      default: RefreshCadenceSchema,
    }),
    writes: z.array(SourceManifestWriteSchema),
  })
  .describe("Declarative manifest describing a built-in data source plug-in.");

export const SourceStatusSchema = z.enum([
  "granted",
  "denied",
  "notDetermined",
  "available",
  "unavailable",
]);

export const CustomSourceCapabilitySchema = z.object({
  id: KeySchema,
  kind: z.enum(["rest", "rss", "mcp", "shortcut"]),
  name: z.string().min(1).max(64),
  fields: z.array(SourceManifestFieldSchema),
  writes: z.array(SourceManifestWriteSchema).optional(),
});

export const CapabilitiesSchema = z
  .object({
    platform: z.enum(["ios", "android"]),
    sources: z.record(z.string(), SourceStatusSchema),
    custom: z.array(CustomSourceCapabilitySchema),
  })
  .describe("Device-reported available data sources and permissions.");

export type SourceDecl = z.infer<typeof SourceDeclSchema>;
export type SourceManifest = z.infer<typeof SourceManifestSchema>;
export type SourceStatus = z.infer<typeof SourceStatusSchema>;
export type CustomSourceCapability = z.infer<typeof CustomSourceCapabilitySchema>;
export type Capabilities = z.infer<typeof CapabilitiesSchema>;
