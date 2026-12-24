// Exports canonical JSON Schemas, valid widget fixtures, and cross-platform conformance vectors.
// Run: /opt/homebrew/bin/bun run export-schema
import { mkdirSync, rmSync, writeFileSync } from "node:fs";
import { resolve } from "node:path";
import { compile } from "../src/engine/compile";
import {
  buildActionVectors,
  buildExpressionVectors,
  buildPlaceholderVectors,
  VALID_FIXTURES,
} from "../src/engine/export/fixtures";
import { canonicalJsonSchema, geminiJsonSchema, modelJsonSchema } from "../src/engine/export/jsonSchema";

const schemaRoot = resolve(import.meta.dir, "../../shared/schema");
const fixturesDir = resolve(schemaRoot, "fixtures");
const conformanceDir = resolve(schemaRoot, "conformance");

mkdirSync(fixturesDir, { recursive: true });
mkdirSync(conformanceDir, { recursive: true });

// 1. JSON Schemas
const canonical = canonicalJsonSchema();
const model = modelJsonSchema();
const { unrolled } = geminiJsonSchema(6);

writeFileSync(resolve(schemaRoot, "widget-v2.schema.json"), JSON.stringify(canonical, null, 2) + "\n");
writeFileSync(resolve(schemaRoot, "widget-v2.model.schema.json"), JSON.stringify(model, null, 2) + "\n");
writeFileSync(resolve(schemaRoot, "widget-v2.model.unrolled.schema.json"), JSON.stringify(unrolled, null, 2) + "\n");

// 2. Valid fixtures with expected initialState
rmSync(fixturesDir, { recursive: true, force: true });
mkdirSync(fixturesDir, { recursive: true });

for (const fx of VALID_FIXTURES) {
  const res = compile(fx.spec, {
    mode: fx.mode,
    prompt: fx.prompt,
    capabilities: fx.capabilities,
  });
  if (!res.ok) {
    console.error(`Fixture ${fx.id} FAILED to compile:`, JSON.stringify(res.errors, null, 2));
    process.exit(1);
  }
  writeFileSync(
    resolve(fixturesDir, `${fx.id}.json`),
    JSON.stringify({ spec: res.spec, expectedInitialState: res.state }, null, 2) + "\n"
  );
}

// 3. Conformance vectors
const exprVectors = buildExpressionVectors();
const placeholderVectors = buildPlaceholderVectors();
const actionVectors = buildActionVectors();

writeFileSync(resolve(conformanceDir, "expressions.json"), JSON.stringify(exprVectors, null, 2) + "\n");
writeFileSync(resolve(conformanceDir, "placeholders.json"), JSON.stringify(placeholderVectors, null, 2) + "\n");
writeFileSync(resolve(conformanceDir, "actions.json"), JSON.stringify(actionVectors, null, 2) + "\n");

const kb = (s: unknown) => (Buffer.byteLength(JSON.stringify(s)) / 1024).toFixed(1) + " KB";
console.log(`Exported schemas: canonical=${kb(canonical)}, model=${kb(model)}, unrolled=${kb(unrolled)}`);
console.log(`Exported ${VALID_FIXTURES.length} fixtures to ${fixturesDir}`);
console.log(`Exported conformance vectors: expressions=${exprVectors.length}, placeholders=${placeholderVectors.length}, actions=${actionVectors.length}`);
