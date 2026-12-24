import type { StateValue } from "../../engine/runtime";
import type { Env } from "../../types";

export class AdapterInputError extends Error {
  status: number;
  constructor(message: string, status = 400) {
    super(message);
    this.name = "AdapterInputError";
    this.status = status;
  }
}

export class AdapterUpstreamError extends Error {
  status: number;
  constructor(message: string, status = 502) {
    super(message);
    this.name = "AdapterUpstreamError";
    this.status = status;
  }
}

export type ServerAdapterContext = {
  params: URLSearchParams;
  env: Env;
  fetchImpl?: typeof fetch;
};

export type ServerAdapterResult = {
  fields: Record<string, StateValue>;
  meta?: Record<string, unknown>;
};

export type ServerSourceAdapter = {
  kind: string;
  cacheTtlSeconds: number;
  normalizeCacheKey(params: URLSearchParams): string;
  fetchFields(ctx: ServerAdapterContext): Promise<ServerAdapterResult>;
};
