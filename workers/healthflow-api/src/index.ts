import type { JwksCache } from './middleware/authentication.ts';
import { IsolateRateLimiter } from './middleware/rate_limit.ts';
import { handleGeminiGenerate } from './routes/gemini.ts';
import { handleUsdaSearch, type UsdaCacheLike } from './routes/usda.ts';
import type { WorkerEnv } from './types.ts';
import {
  buildSecurityHeaders,
  errorResponse,
  jsonResponse,
  parseAllowedOrigins,
} from './utils/http.ts';

export interface WorkerDeps {
  fetcher?: typeof fetch;
  rateLimiter?: IsolateRateLimiter;
  jwksCache?: JwksCache;
  usdaCache?: UsdaCacheLike | null;
  nowSeconds?: () => number;
}

const sharedRateLimiter = new IsolateRateLimiter();

export function createWorkerHandler(deps: WorkerDeps = {}) {
  const rateLimiter = deps.rateLimiter ?? sharedRateLimiter;

  return {
    async fetch(request: Request, env: WorkerEnv): Promise<Response> {
      const url = new URL(request.url);
      const allowedOrigins = parseAllowedOrigins(env.ALLOWED_ORIGINS);
      const headers = buildSecurityHeaders(
        request.headers.get('Origin'),
        allowedOrigins,
      );
      const incomingId = request.headers.get('X-Request-Id')?.trim();
      const requestId =
        incomingId && /^[A-Za-z0-9._-]{1,64}$/.test(incomingId)
          ? incomingId
          : crypto.randomUUID();
      headers.set('X-Request-Id', requestId);

      if (request.method === 'OPTIONS') {
        return new Response(null, { status: 204, headers });
      }

      if (url.pathname === '/health' && request.method === 'GET') {
        return jsonResponse({ status: 'ok', service: 'healthflow-api' }, 200, headers);
      }

      if (url.pathname === '/api/v1/gemini/generate') {
        return handleGeminiGenerate(request, env, headers, {
          fetcher: deps.fetcher,
          rateLimiter,
          jwksCache: deps.jwksCache,
          nowSeconds: deps.nowSeconds,
        });
      }

      if (url.pathname === '/api/v1/usda/foods/search') {
        return handleUsdaSearch(request, env, headers, {
          fetcher: deps.fetcher,
          rateLimiter,
          cache: deps.usdaCache,
        });
      }

      return errorResponse('not_found', 'Endpoint not found.', 404, headers);
    },
  };
}

export default createWorkerHandler();
