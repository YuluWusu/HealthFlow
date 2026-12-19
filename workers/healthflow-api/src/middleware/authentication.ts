import { base64UrlToBytes, decodeBase64UrlJson } from '../utils/http.ts';
import type { AuthenticatedUser } from '../types.ts';

const FIREBASE_JWKS_URL =
  'https://www.googleapis.com/service_accounts/v1/jwk/securetoken@system.gserviceaccount.com';
const DEFAULT_JWKS_TTL_MS = 60 * 60 * 1000;
const CLOCK_SKEW_SECONDS = 60;

interface JwtHeader {
  alg?: unknown;
  kid?: unknown;
}

interface JwtPayload {
  iss?: unknown;
  aud?: unknown;
  exp?: unknown;
  iat?: unknown;
  auth_time?: unknown;
  sub?: unknown;
  email_verified?: unknown;
}

interface JwksResponse {
  keys?: Array<JsonWebKey & { kid?: string; alg?: string; use?: string }>;
}

interface CachedJwks {
  expiresAtMs: number;
  keysById: Map<string, JsonWebKey>;
}

export class AuthError extends Error {
  readonly status: number;
  readonly code: string;

  constructor(code: string, message: string, status = 401) {
    super(message);
    this.code = code;
    this.status = status;
  }
}

export interface VerifyTokenOptions {
  projectId: string;
  fetcher?: typeof fetch;
  nowSeconds?: () => number;
  jwksCache?: JwksCache;
}

export class JwksCache {
  private cached: CachedJwks | null = null;

  clear(): void {
    this.cached = null;
  }

  async getKey(
    kid: string,
    fetcher: typeof fetch,
    nowMs: number,
  ): Promise<JsonWebKey | undefined> {
    if (this.cached && nowMs < this.cached.expiresAtMs) {
      const hit = this.cached.keysById.get(kid);
      if (hit) return hit;
    }

    const res = await fetcher(FIREBASE_JWKS_URL, {
      method: 'GET',
      headers: { Accept: 'application/json' },
    });
    if (!res.ok) {
      throw new AuthError(
        'auth_jwks_unavailable',
        'Unable to verify authentication token at this time.',
        503,
      );
    }

    const data = (await res.json()) as JwksResponse;
    const keysById = new Map<string, JsonWebKey>();
    for (const key of data.keys ?? []) {
      if (key.kid && key.kty === 'RSA') {
        keysById.set(key.kid, key);
      }
    }

    const cacheControl = res.headers.get('Cache-Control') ?? '';
    const maxAgeMatch = /max-age=(\d+)/i.exec(cacheControl);
    const ttlMs = maxAgeMatch
      ? Math.max(60, Number.parseInt(maxAgeMatch[1], 10)) * 1000
      : DEFAULT_JWKS_TTL_MS;

    this.cached = { expiresAtMs: nowMs + ttlMs, keysById };
    return keysById.get(kid);
  }
}

const defaultJwksCache = new JwksCache();

export function extractBearerToken(authHeader: string | null): string {
  if (!authHeader) {
    throw new AuthError('auth_missing', 'Missing Authorization header.');
  }
  const match = /^Bearer\s+(\S+)$/i.exec(authHeader.trim());
  if (!match) {
    throw new AuthError(
      'auth_malformed',
      'Authorization header must use Bearer token scheme.',
    );
  }
  return match[1];
}

export async function verifyFirebaseIdToken(
  token: string,
  options: VerifyTokenOptions,
): Promise<AuthenticatedUser> {
  const projectId = options.projectId.trim();
  if (!projectId) {
    throw new AuthError(
      'auth_not_configured',
      'Firebase authentication verifier is not configured.',
      503,
    );
  }

  const parts = token.split('.');
  if (parts.length !== 3 || parts.some((p) => p.length === 0)) {
    throw new AuthError('auth_invalid_token', 'Invalid authentication token.');
  }

  let header: JwtHeader;
  let payload: JwtPayload;
  let signatureBytes: Uint8Array;
  try {
    header = decodeBase64UrlJson<JwtHeader>(parts[0]);
    payload = decodeBase64UrlJson<JwtPayload>(parts[1]);
    signatureBytes = base64UrlToBytes(parts[2]);
  } catch {
    throw new AuthError('auth_invalid_token', 'Invalid authentication token.');
  }

  if (header.alg !== 'RS256' || typeof header.kid !== 'string' || !header.kid) {
    throw new AuthError(
      'auth_invalid_header',
      'Unsupported token signing algorithm or key ID.',
    );
  }

  const nowSeconds = (options.nowSeconds ?? (() => Math.floor(Date.now() / 1000)))();
  const expectedIssuer = `https://securetoken.google.com/${projectId}`;

  if (payload.iss !== expectedIssuer) {
    throw new AuthError('auth_invalid_issuer', 'Invalid token issuer.');
  }
  if (payload.aud !== projectId) {
    throw new AuthError('auth_invalid_audience', 'Invalid token audience.');
  }
  if (typeof payload.exp !== 'number' || !Number.isFinite(payload.exp)) {
    throw new AuthError('auth_invalid_exp', 'Token missing valid expiration.');
  }
  if (payload.exp <= nowSeconds - CLOCK_SKEW_SECONDS) {
    throw new AuthError('auth_expired', 'Authentication token has expired.');
  }
  if (
    typeof payload.iat !== 'number' ||
    !Number.isFinite(payload.iat) ||
    payload.iat > nowSeconds + CLOCK_SKEW_SECONDS
  ) {
    throw new AuthError('auth_invalid_iat', 'Token issued-at claim is invalid.');
  }
  if (
    payload.auth_time !== undefined &&
    (typeof payload.auth_time !== 'number' ||
      !Number.isFinite(payload.auth_time) ||
      payload.auth_time > nowSeconds + CLOCK_SKEW_SECONDS)
  ) {
    throw new AuthError(
      'auth_invalid_auth_time',
      'Token auth_time claim is invalid.',
    );
  }
  if (
    typeof payload.sub !== 'string' ||
    payload.sub.trim().length === 0 ||
    payload.sub.length > 128
  ) {
    throw new AuthError('auth_invalid_sub', 'Token subject claim is invalid.');
  }

  const jwk = await (options.jwksCache ?? defaultJwksCache).getKey(
    header.kid,
    options.fetcher ?? fetch,
    nowSeconds * 1000,
  );
  if (!jwk) {
    throw new AuthError(
      'auth_unknown_key',
      'Authentication token signing key not recognized.',
    );
  }

  let cryptoKey: CryptoKey;
  try {
    cryptoKey = await crypto.subtle.importKey(
      'jwk',
      jwk,
      { name: 'RSASSA-PKCS1-v1_5', hash: 'SHA-256' },
      false,
      ['verify'],
    );
  } catch {
    throw new AuthError(
      'auth_key_import_failed',
      'Failed to load token verification key.',
      503,
    );
  }

  const signedBytes = new TextEncoder().encode(`${parts[0]}.${parts[1]}`);
  const valid = await crypto.subtle.verify(
    'RSASSA-PKCS1-v1_5',
    cryptoKey,
    signatureBytes,
    signedBytes,
  );
  if (!valid) {
    throw new AuthError(
      'auth_invalid_signature',
      'Authentication token signature is invalid.',
    );
  }

  return {
    uid: payload.sub,
    emailVerified: payload.email_verified === true,
  };
}
