import { APPLE_ISS, BUNDLE_ID, SESSION_TTL_SEC } from "./types";

export function bytesToB64url(bytes: Uint8Array): string {
  let bin = "";
  for (let i = 0; i < bytes.length; i++) bin += String.fromCharCode(bytes[i]);
  return btoa(bin).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
}

export function b64urlToBytes(str: string): Uint8Array {
  const b64 = str.replace(/-/g, "+").replace(/_/g, "/") + "=".repeat((4 - (str.length % 4)) % 4);
  const bin = atob(b64);
  const bytes = new Uint8Array(bin.length);
  for (let i = 0; i < bin.length; i++) bytes[i] = bin.charCodeAt(i);
  return bytes;
}

export function b64ToBytes(str: string): Uint8Array {
  const bin = atob(str);
  const bytes = new Uint8Array(bin.length);
  for (let i = 0; i < bin.length; i++) bytes[i] = bin.charCodeAt(i);
  return bytes;
}

export async function sha256Hex(str: string): Promise<string> {
  const digest = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(str));
  return Array.from(new Uint8Array(digest))
    .map((b) => b.toString(16).padStart(2, "0"))
    .join("");
}

export async function getAppleJwks(): Promise<Array<JsonWebKey & { kid?: string }>> {
  const now = Date.now();
  if (appleJwksCache.keys && now < appleJwksCache.expiresAt) {
    return appleJwksCache.keys;
  }
  const resp = await fetch("https://appleid.apple.com/auth/keys");
  if (!resp.ok) throw new Error("apple_jwks_fetch_failed");
  const data = (await resp.json()) as { keys?: Array<JsonWebKey & { kid?: string }> };
  if (!Array.isArray(data.keys)) throw new Error("invalid_apple_jwks");
  appleJwksCache = { keys: data.keys, expiresAt: now + 3600 * 1000 };
  return data.keys;
}

export async function verifyAppleIdentityToken(token: string, rawNonce: string): Promise<{ sub: string }> {
  const parts = String(token || "").split(".");
  if (parts.length !== 3) throw new Error("invalid_token_format");
  const [headerB64, payloadB64, sigB64] = parts;
  const header = JSON.parse(new TextDecoder().decode(b64urlToBytes(headerB64))) as {
    alg?: string;
    kid?: string;
  };
  const payload = JSON.parse(new TextDecoder().decode(b64urlToBytes(payloadB64))) as {
    iss?: string;
    aud?: string;
    exp?: number;
    sub?: string;
    nonce?: string;
  };

  if (header.alg !== "RS256" || !header.kid) throw new Error("unsupported_alg");
  if (payload.iss !== APPLE_ISS) throw new Error("invalid_issuer");
  if (payload.aud !== BUNDLE_ID) throw new Error("invalid_audience");
  const now = Math.floor(Date.now() / 1000);
  if (typeof payload.exp !== "number" || payload.exp <= now) throw new Error("token_expired");
  if (!payload.sub || typeof payload.sub !== "string") throw new Error("missing_sub");

  if (rawNonce) {
    const expectedNonce = await sha256Hex(rawNonce);
    if (payload.nonce !== expectedNonce) throw new Error("nonce_mismatch");
  }

  let keys = await getAppleJwks();
  let jwk = keys.find((k) => k.kid === header.kid);
  if (!jwk) {
    appleJwksCache = { keys: null, expiresAt: 0 };
    keys = await getAppleJwks();
    jwk = keys.find((k) => k.kid === header.kid);
  }
  if (!jwk) throw new Error("apple_key_not_found");

  const pubKey = await crypto.subtle.importKey(
    "jwk",
    jwk,
    { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" },
    false,
    ["verify"]
  );
  const signedData = new TextEncoder().encode(`${headerB64}.${payloadB64}`);
  const sig = b64urlToBytes(sigB64);
  const ok = await crypto.subtle.verify("RSASSA-PKCS1-v1_5", pubKey, sig, signedData);
  if (!ok) throw new Error("invalid_apple_signature");

  return { sub: payload.sub };
}

export async function importHmacKey(secret: string): Promise<CryptoKey> {
  return crypto.subtle.importKey(
    "raw",
    new TextEncoder().encode(secret),
    { name: "HMAC", hash: "SHA-256" },
    false,
    ["sign", "verify"]
  );
}

export async function signSessionToken(sub: string, secret: string): Promise<string> {
  const now = Math.floor(Date.now() / 1000);
  const headerB64 = bytesToB64url(new TextEncoder().encode(JSON.stringify({ alg: "HS256", typ: "JWT" })));
  const payloadB64 = bytesToB64url(
    new TextEncoder().encode(JSON.stringify({ sub, iat: now, exp: now + SESSION_TTL_SEC }))
  );
  const signingInput = `${headerB64}.${payloadB64}`;
  const key = await importHmacKey(secret);
  const sig = await crypto.subtle.sign("HMAC", key, new TextEncoder().encode(signingInput));
  return `${signingInput}.${bytesToB64url(new Uint8Array(sig))}`;
}

export async function verifySessionToken(req: Request, secret?: string): Promise<string> {
  if (!secret) throw new Error("auth_not_configured");
  const auth = req.headers.get("Authorization") || "";
  if (!auth.startsWith("Bearer ")) throw new Error("missing_bearer_token");
  const token = auth.slice(7).trim();
  const parts = token.split(".");
  if (parts.length !== 3) throw new Error("invalid_session_token");
  const [headerB64, payloadB64, sigB64] = parts;
  const key = await importHmacKey(secret);
  const ok = await crypto.subtle.verify(
    "HMAC",
    key,
    b64urlToBytes(sigB64),
    new TextEncoder().encode(`${headerB64}.${payloadB64}`)
  );
  if (!ok) throw new Error("invalid_session_signature");
  const payload = JSON.parse(new TextDecoder().decode(b64urlToBytes(payloadB64))) as {
    exp?: number;
    sub?: string;
  };
  const now = Math.floor(Date.now() / 1000);
  if (typeof payload.exp !== "number" || payload.exp <= now) throw new Error("session_expired");
  if (!payload.sub || typeof payload.sub !== "string") throw new Error("missing_sub");
  return payload.sub;
}

export function readDerLen(buf: Uint8Array, off: number): { len: number; off: number } {
  let len = buf[off++];
  if (len & 0x80) {
    const n = len & 0x7f;
    len = 0;
    for (let i = 0; i < n; i++) len = (len << 8) | buf[off++];
  }
  return { len, off };
}

export function extractSpkiFromCertDer(der: Uint8Array): Uint8Array {
  let pos = 0;
  if (der[pos++] !== 0x30) throw new Error("invalid_cert");
  pos = readDerLen(der, pos).off;
  if (der[pos++] !== 0x30) throw new Error("invalid_tbs");
  const tbs = readDerLen(der, pos);
  pos = tbs.off;
  const tbsEnd = tbs.off + tbs.len;

  let idx = 0;
  if (der[pos] === 0xa0) {
    const v = readDerLen(der, pos + 1);
    pos = v.off + v.len;
  }
  while (pos < tbsEnd && idx < 5) {
    pos++;
    const f = readDerLen(der, pos);
    pos = f.off + f.len;
    idx++;
  }
  if (idx !== 5 || pos >= tbsEnd) throw new Error("spki_not_found");
  const spkiStart = pos;
  if (der[pos++] !== 0x30) throw new Error("invalid_spki");
  const spki = readDerLen(der, pos);
  return der.slice(spkiStart, spki.off + spki.len);
}

export async function verifyStoreKitJWS(jws: string): Promise<Record<string, unknown>> {
  const parts = jws.split(".");
  if (parts.length !== 3) throw new Error("invalid_jws_format");
  const [headerB64, payloadB64, sigB64] = parts;
  const header = JSON.parse(new TextDecoder().decode(b64urlToBytes(headerB64))) as {
    alg?: string;
    x5c?: string[];
  };
  const payload = JSON.parse(new TextDecoder().decode(b64urlToBytes(payloadB64))) as Record<string, unknown>;

  if (header.alg !== "ES256") throw new Error("unsupported_alg");
  if (!Array.isArray(header.x5c) || header.x5c.length < 2) throw new Error("missing_x5c");

  const leafDer = b64ToBytes(header.x5c[0]);
  const spkiDer = extractSpkiFromCertDer(leafDer);
  const pubKey = await crypto.subtle.importKey(
    "spki",
    spkiDer,
    { name: "ECDSA", namedCurve: "P-256" },
    false,
    ["verify"]
  );
  const signedData = new TextEncoder().encode(`${headerB64}.${payloadB64}`);
  const signature = b64urlToBytes(sigB64);
  const ok = await crypto.subtle.verify(
    { name: "ECDSA", hash: "SHA-256" },
    pubKey,
    signature,
    signedData
  );
  if (!ok) throw new Error("invalid_signature");

  if (payload.bundleId && payload.bundleId !== BUNDLE_ID) {
    throw new Error("bundle_id_mismatch");
  }
  return payload;
}

