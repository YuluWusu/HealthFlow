export interface RateLimitDecision {
  allowed: boolean;
  retryAfterSeconds: number;
  remaining: number;
}

/**
 * Best-effort per-isolate sliding-window rate limiter.
 *
 * IMPORTANT: Cloudflare Worker isolates are ephemeral and do not share memory
 * globally across PoPs. This guard reduces accidental bursts inside a single
 * isolate, NOT globally consistent abuse protection. Configure Cloudflare WAF
 * Rate Limiting Rules (or a Durable Object counter) for global enforcement.
 */
export class IsolateRateLimiter {
  private readonly buckets = new Map<string, number[]>();
  private readonly maxTrackedKeys: number;

  constructor(maxTrackedKeys = 2000) {
    this.maxTrackedKeys = maxTrackedKeys;
  }

  check(
    key: string,
    limit: number,
    windowMs: number,
    nowMs = Date.now(),
  ): RateLimitDecision {
    if (limit <= 0) {
      return { allowed: false, retryAfterSeconds: Math.ceil(windowMs / 1000), remaining: 0 };
    }

    const cutoff = nowMs - windowMs;
    const existing = this.buckets.get(key) ?? [];
    const active = existing.filter((ts) => ts > cutoff);

    if (active.length >= limit) {
      const oldest = active[0];
      const retryAfterMs = Math.max(1000, oldest + windowMs - nowMs);
      this.buckets.set(key, active);
      return {
        allowed: false,
        retryAfterSeconds: Math.ceil(retryAfterMs / 1000),
        remaining: 0,
      };
    }

    active.push(nowMs);
    this.buckets.set(key, active);
    this.pruneIfNeeded(cutoff);

    return {
      allowed: true,
      retryAfterSeconds: 0,
      remaining: Math.max(0, limit - active.length),
    };
  }

  private pruneIfNeeded(cutoff: number): void {
    if (this.buckets.size <= this.maxTrackedKeys) return;
    for (const [k, timestamps] of this.buckets.entries()) {
      const active = timestamps.filter((ts) => ts > cutoff);
      if (active.length === 0) {
        this.buckets.delete(k);
      } else {
        this.buckets.set(k, active);
      }
      if (this.buckets.size <= this.maxTrackedKeys) break;
    }
  }
}

export function parsePositiveInt(
  raw: string | undefined,
  fallback: number,
): number {
  if (!raw) return fallback;
  const parsed = Number.parseInt(raw, 10);
  return Number.isFinite(parsed) && parsed > 0 ? parsed : fallback;
}

export function getClientKey(request: Request, prefix: string): string {
  const ip =
    request.headers.get('CF-Connecting-IP') ??
    request.headers.get('X-Forwarded-For')?.split(',')[0]?.trim() ??
    'unknown';
  return `${prefix}:${ip}`;
}
