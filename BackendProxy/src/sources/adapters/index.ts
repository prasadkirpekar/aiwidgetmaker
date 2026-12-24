import type { StateValue } from "../../engine/runtime";
import type { Env, ExecutionContext } from "../../types";
import { AdapterInputError, type ServerSourceAdapter } from "./types";
import { weatherAdapter } from "./weather";

export { AdapterInputError, AdapterUpstreamError } from "./types";
export type { ServerAdapterContext, ServerAdapterResult, ServerSourceAdapter } from "./types";

export const SERVER_ADAPTERS = new Map<string, ServerSourceAdapter>([
  [weatherAdapter.kind, weatherAdapter],
]);

export type AdapterExecutionPayload = {
  ok: true;
  kind: string;
  cached: boolean;
  refreshedAt: string;
  fields: Record<string, StateValue>;
  meta?: Record<string, unknown>;
};

export async function executeServerAdapter(
  kind: string,
  params: URLSearchParams,
  env: Env,
  ctx?: ExecutionContext,
  fetchImpl?: typeof fetch
): Promise<AdapterExecutionPayload> {
  const adapter = SERVER_ADAPTERS.get(kind);
  if (!adapter) {
    throw new AdapterInputError(`Unknown server data source '${kind}'.`, 404);
  }

  const normalizedKey = adapter.normalizeCacheKey(params);
  const cacheUrl = `https://cache.aiwidgetmaker.internal/v1/data/${encodeURIComponent(kind)}?${normalizedKey}`;
  const edgeCache =
    typeof caches !== "undefined"
      ? (caches as unknown as { default?: Cache }).default
      : undefined;
  const cacheKey = new Request(cacheUrl, { method: "GET" });

  if (edgeCache && !fetchImpl) {
    const hit = await edgeCache.match(cacheKey).catch(() => undefined);
    if (hit) {
      const cachedJson = (await hit.json()) as AdapterExecutionPayload;
      return { ...cachedJson, cached: true };
    }
  }

  const result = await adapter.fetchFields({ params, env, fetchImpl });
  const payload: AdapterExecutionPayload = {
    ok: true,
    kind: adapter.kind,
    cached: false,
    refreshedAt: new Date().toISOString(),
    fields: result.fields,
    ...(result.meta ? { meta: result.meta } : {}),
  };

  if (edgeCache && !fetchImpl) {
    const cachedResp = new Response(JSON.stringify(payload), {
      status: 200,
      headers: {
        "content-type": "application/json",
        "cache-control": `public, max-age=${adapter.cacheTtlSeconds}`,
      },
    });
    const putPromise = edgeCache.put(cacheKey, cachedResp).catch(() => {});
    if (ctx?.waitUntil) ctx.waitUntil(putPromise);
    else await putPromise;
  }

  return payload;
}
