import {
  getClientKey,
  parsePositiveInt,
  type IsolateRateLimiter,
} from '../middleware/rate_limit.ts';
import {
  validateUsdaSearchParams,
  ValidationError,
} from '../middleware/validation.ts';
import type { UsdaFoodPayload, WorkerEnv } from '../types.ts';
import {
  errorResponse,
  fetchWithTimeout,
  jsonResponse,
} from '../utils/http.ts';

const USDA_SEARCH_URL = 'https://api.nal.usda.gov/fdc/v1/foods/search';
const USDA_DATA_TYPES = 'Foundation,SR Legacy,Survey (FNDDS)';
const USDA_TIMEOUT_MS = 12_000;
const USDA_CACHE_TTL_SECONDS = 6 * 60 * 60;
const RATE_LIMIT_WINDOW_MS = 60_000;
const DEFAULT_USDA_LIMIT_PER_MIN = 30;

const ALLOWED_NUTRIENT_IDS = new Set([
  1003, // Protein
  1004, // Total lipid (fat)
  1005, // Carbohydrate
  1008, // Energy (kcal)
  1079, // Fiber
  1087, // Calcium
  1089, // Iron
  1093, // Sodium
  2000, // Sugars
  2047, // Energy (Atwater General Factors)
  2048, // Energy (Atwater Specific Factors)
]);

export interface UsdaCacheLike {
  match(request: Request): Promise<Response | undefined>;
  put(request: Request, response: Response): Promise<void>;
}

export interface UsdaHandlerDeps {
  fetcher?: typeof fetch;
  rateLimiter: IsolateRateLimiter;
  cache?: UsdaCacheLike | null;
}

export function sanitizeUsdaFoods(rawFoods: unknown): UsdaFoodPayload[] {
  if (!Array.isArray(rawFoods)) return [];
  const results: UsdaFoodPayload[] = [];
  for (const item of rawFoods) {
    if (item === null || typeof item !== 'object') continue;
    const record = item as Record<string, unknown>;
    const fdcId = record.fdcId;
    const description = record.description;
    if (typeof fdcId !== 'number' || typeof description !== 'string') continue;

    const foodNutrients: Array<{ nutrientId: number; value: number }> = [];
    if (Array.isArray(record.foodNutrients)) {
      for (const nutrient of record.foodNutrients) {
        if (nutrient === null || typeof nutrient !== 'object') continue;
        const n = nutrient as Record<string, unknown>;
        if (
          typeof n.nutrientId === 'number' &&
          typeof n.value === 'number' &&
          Number.isFinite(n.value) &&
          ALLOWED_NUTRIENT_IDS.has(n.nutrientId)
        ) {
          foodNutrients.push({ nutrientId: n.nutrientId, value: n.value });
        }
      }
    }

    results.push({ fdcId, description, foodNutrients });
  }
  return results;
}

function getDefaultCache(): UsdaCacheLike | null {
  const globalCaches = (globalThis as { caches?: { default?: UsdaCacheLike } })
    .caches;
  return globalCaches?.default ?? null;
}

export async function handleUsdaSearch(
  request: Request,
  env: WorkerEnv,
  headers: Headers,
  deps: UsdaHandlerDeps,
): Promise<Response> {
  if (request.method !== 'GET') {
    const next = new Headers(headers);
    next.set('Allow', 'GET, OPTIONS');
    return errorResponse(
      'method_not_allowed',
      'Use GET for /api/v1/usda/foods/search.',
      405,
      next,
    );
  }

  const apiKey = env.USDA_API_KEY?.trim() ?? '';
  if (!apiKey) {
    return errorResponse(
      'service_unconfigured',
      'USDA proxy service is not configured on the server.',
      503,
      headers,
    );
  }

  const limit = parsePositiveInt(
    env.RATE_LIMIT_USDA_PER_MIN,
    DEFAULT_USDA_LIMIT_PER_MIN,
  );
  const decision = deps.rateLimiter.check(
    getClientKey(request, 'usda-ip'),
    limit,
    RATE_LIMIT_WINDOW_MS,
  );
  if (!decision.allowed) {
    const next = new Headers(headers);
    next.set('Retry-After', String(decision.retryAfterSeconds));
    return errorResponse(
      'rate_limited',
      'Too many food search requests. Please retry shortly.',
      429,
      next,
      { retryAfterSeconds: decision.retryAfterSeconds },
    );
  }

  let query: string;
  let pageSize: number;
  try {
    const validated = validateUsdaSearchParams(new URL(request.url));
    query = validated.query;
    pageSize = validated.pageSize;
  } catch (err) {
    if (err instanceof ValidationError) {
      return errorResponse(err.code, err.message, err.status, headers);
    }
    return errorResponse(
      'invalid_request',
      'Invalid search parameters.',
      400,
      headers,
    );
  }

  // Normalized cache key contains NO credentials or user identifiers.
  const cacheUrl = new URL(request.url);
  cacheUrl.search = new URLSearchParams({
    query: query.toLowerCase(),
    pageSize: String(pageSize),
  }).toString();
  const cacheKey = new Request(cacheUrl.toString(), { method: 'GET' });
  const cache = deps.cache === undefined ? getDefaultCache() : deps.cache;

  if (cache) {
    const cached = await cache.match(cacheKey);
    if (cached) {
      const next = new Headers(headers);
      next.set('Content-Type', 'application/json; charset=utf-8');
      next.set('Cache-Control', `public, max-age=${USDA_CACHE_TTL_SECONDS}`);
      next.set('X-Cache', 'HIT');
      return new Response(cached.body, { status: 200, headers: next });
    }
  }

  const upstreamUrl = new URL(USDA_SEARCH_URL);
  upstreamUrl.searchParams.set('api_key', apiKey);
  upstreamUrl.searchParams.set('query', query);
  upstreamUrl.searchParams.set('pageSize', String(pageSize));
  upstreamUrl.searchParams.set('dataType', USDA_DATA_TYPES);

  const requestId = headers.get('X-Request-Id') ?? 'unknown';
  const startedAtMs = Date.now();
  const fetcher = deps.fetcher ?? fetch;
  try {
    const upstreamRes = await fetchWithTimeout(
      upstreamUrl.toString(),
      { method: 'GET', headers: { Accept: 'application/json' } },
      USDA_TIMEOUT_MS,
      fetcher,
    );
    const durationMs = Date.now() - startedAtMs;
    const upstreamIntercept = upstreamRes.headers.get('X-Nginx-Intercept') ?? undefined;

    if (upstreamRes.status === 429) {
      console.warn(
        JSON.stringify({
          event: 'usda_upstream_rate_limited',
          requestId,
          status: 429,
          durationMs,
        }),
      );
      return errorResponse(
        'upstream_rate_limited',
        'USDA search quota reached. Please try again later.',
        429,
        headers,
        { upstreamStatus: 429 },
      );
    }
    if (upstreamRes.status === 401 || upstreamRes.status === 403) {
      console.error(
        JSON.stringify({
          event: 'usda_upstream_auth_failed',
          requestId,
          status: upstreamRes.status,
          durationMs,
        }),
      );
      return errorResponse(
        'upstream_auth_failed',
        'Food search service credentials were rejected by upstream provider.',
        502,
        headers,
        { upstreamStatus: upstreamRes.status },
      );
    }
    if (!upstreamRes.ok) {
      console.error(
        JSON.stringify({
          event: 'usda_upstream_error',
          requestId,
          status: upstreamRes.status,
          durationMs,
          ...(upstreamIntercept ? { upstreamIntercept } : {}),
        }),
      );
      return errorResponse(
        'upstream_error',
        'Food search provider returned an error.',
        502,
        headers,
        {
          upstreamStatus: upstreamRes.status,
          ...(upstreamIntercept ? { upstreamIntercept } : {}),
        },
      );
    }

    const raw = (await upstreamRes.json()) as { foods?: unknown };
    const foods = sanitizeUsdaFoods(raw.foods);
    console.info(
      JSON.stringify({
        event: 'usda_search_ok',
        requestId,
        status: 200,
        durationMs,
        resultCount: foods.length,
      }),
    );
    const cacheHeaders = new Headers(headers);
    cacheHeaders.set('Cache-Control', `public, max-age=${USDA_CACHE_TTL_SECONDS}`);
    cacheHeaders.set('X-Cache', 'MISS');

    const response = jsonResponse({ foods }, 200, cacheHeaders);
    if (cache) {
      await cache.put(cacheKey, response.clone());
    }
    return response;
  } catch (err) {
    const durationMs = Date.now() - startedAtMs;
    if (err instanceof Error && err.name === 'AbortError') {
      console.warn(
        JSON.stringify({
          event: 'usda_upstream_timeout',
          requestId,
          durationMs,
        }),
      );
      return errorResponse(
        'upstream_timeout',
        'Food search provider timed out.',
        504,
        headers,
      );
    }
    console.warn(
      JSON.stringify({
        event: 'usda_upstream_exception',
        requestId,
        durationMs,
        errorName: err instanceof Error ? err.name : 'UnknownError',
      }),
    );
    return errorResponse(
      'upstream_unavailable',
      'Unable to reach food search provider.',
      502,
      headers,
    );
  }
}
