import assert from 'node:assert/strict';
import test from 'node:test';

import { createWorkerHandler } from '../src/index.ts';
import { JwksCache } from '../src/middleware/authentication.ts';
import { IsolateRateLimiter } from '../src/middleware/rate_limit.ts';
import type { UsdaCacheLike } from '../src/routes/usda.ts';
import type { WorkerEnv } from '../src/types.ts';

function toBase64Url(bytes: Uint8Array): string {
  let binary = '';
  for (const byte of bytes) {
    binary += String.fromCharCode(byte);
  }
  return btoa(binary).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
}

function jsonBase64Url(value: unknown): string {
  return toBase64Url(new TextEncoder().encode(JSON.stringify(value)));
}

async function createTestKeyPair() {
  const pair = (await crypto.subtle.generateKey(
    {
      name: 'RSASSA-PKCS1-v1_5',
      modulusLength: 2048,
      publicExponent: new Uint8Array([1, 0, 1]),
      hash: 'SHA-256',
    },
    true,
    ['sign', 'verify'],
  )) as CryptoKeyPair;
  const publicJwk = await crypto.subtle.exportKey('jwk', pair.publicKey);
  return {
    privateKey: pair.privateKey,
    publicJwk: { ...publicJwk, kid: 'test-key-1', alg: 'RS256', use: 'sig' },
  };
}

async function signJwt(
  privateKey: CryptoKey,
  payload: Record<string, unknown>,
  kid = 'test-key-1',
): Promise<string> {
  const header = jsonBase64Url({ alg: 'RS256', typ: 'JWT', kid });
  const body = jsonBase64Url(payload);
  const input = `${header}.${body}`;
  const sig = await crypto.subtle.sign(
    'RSASSA-PKCS1-v1_5',
    privateKey,
    new TextEncoder().encode(input),
  );
  return `${input}.${toBase64Url(new Uint8Array(sig))}`;
}

function makeMemoryCache(): UsdaCacheLike {
  const store = new Map<string, Response>();
  return {
    async match(req: Request) {
      const hit = store.get(req.url);
      return hit ? hit.clone() : undefined;
    },
    async put(req: Request, res: Response) {
      store.set(req.url, res.clone());
    },
  };
}

const FIXED_NOW = 1_760_000_000;
const PROJECT_ID = 'healthflow-test';

function validPayload(overrides: Record<string, unknown> = {}) {
  return {
    iss: `https://securetoken.google.com/${PROJECT_ID}`,
    aud: PROJECT_ID,
    exp: FIXED_NOW + 3600,
    iat: FIXED_NOW - 10,
    auth_time: FIXED_NOW - 10,
    sub: 'user-abc-123',
    email_verified: true,
    ...overrides,
  };
}

function baseEnv(overrides: Partial<WorkerEnv> = {}): WorkerEnv {
  return {
    GEMINI_API_KEY: 'test-gemini-secret-never-leak',
    USDA_API_KEY: 'test-usda-secret-never-leak',
    FIREBASE_PROJECT_ID: PROJECT_ID,
    ALLOWED_ORIGINS: 'https://healthflow.example.com',
    ...overrides,
  };
}

test('health endpoint returns ok', async () => {
  const worker = createWorkerHandler({ rateLimiter: new IsolateRateLimiter() });
  const res = await worker.fetch(new Request('https://api.test/health'), baseEnv());
  assert.equal(res.status, 200);
  const data = (await res.json()) as { status: string };
  assert.equal(data.status, 'ok');
});

test('unknown path returns 404', async () => {
  const worker = createWorkerHandler({ rateLimiter: new IsolateRateLimiter() });
  const res = await worker.fetch(
    new Request('https://api.test/api/v1/arbitrary?url=https://evil.com'),
    baseEnv(),
  );
  assert.equal(res.status, 404);
});

test('gemini endpoint rejects missing Authorization token', async () => {
  const worker = createWorkerHandler({ rateLimiter: new IsolateRateLimiter() });
  const res = await worker.fetch(
    new Request('https://api.test/api/v1/gemini/generate', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ question: 'BMI là gì?' }),
    }),
    baseEnv(),
  );
  assert.equal(res.status, 401);
});

test('gemini endpoint verifies valid Firebase JWT and falls back across models', async () => {
  const { privateKey, publicJwk } = await createTestKeyPair();
  const token = await signJwt(privateKey, validPayload());
  const calledUrls: string[] = [];
  const sentHeaders: Headers[] = [];

  const mockFetch: typeof fetch = async (input, init) => {
    const url = String(input);
    calledUrls.push(url);
    if (url.includes('googleapis.com/service_accounts/v1/jwk/')) {
      return new Response(JSON.stringify({ keys: [publicJwk] }), {
        status: 200,
        headers: { 'Cache-Control': 'public, max-age=3600' },
      });
    }
    sentHeaders.push(new Headers(init?.headers));
    if (url.includes('gemini-3-flash-preview')) {
      return new Response('overloaded', { status: 503 });
    }
    return new Response(
      JSON.stringify({
        candidates: [
          {
            finishReason: 'STOP',
            content: { parts: [{ text: '**Kết quả**: Chỉ số ổn định.' }] },
          },
        ],
      }),
      { status: 200 },
    );
  };

  const worker = createWorkerHandler({
    fetcher: mockFetch,
    jwksCache: new JwksCache(),
    rateLimiter: new IsolateRateLimiter(),
    nowSeconds: () => FIXED_NOW,
  });

  const res = await worker.fetch(
    new Request('https://api.test/api/v1/gemini/generate', {
      method: 'POST',
      headers: {
        Authorization: `Bearer ${token}`,
        'Content-Type': 'application/json',
      },
      body: JSON.stringify({
        question: 'BMI của tôi có ổn không?',
        dataSummary: 'BMI: 21.5',
        completeResponse: true,
      }),
    }),
    baseEnv(),
  );

  assert.equal(res.status, 200);
  const body = (await res.json()) as { text: string; model: string; finishReason: string };
  assert.equal(body.text, 'Kết quả: Chỉ số ổn định.');
  assert.equal(body.model, 'gemini-3.1-flash-lite-preview');
  assert.equal(body.finishReason, 'STOP');
  assert.equal(JSON.stringify(body).includes('test-gemini-secret-never-leak'), false);
  assert.equal(sentHeaders[0].get('x-goog-api-key'), 'test-gemini-secret-never-leak');
  assert.equal(sentHeaders[0].get('Authorization'), null);
  assert.ok(calledUrls.some((u) => u.includes('gemini-3-flash-preview')));
});

test('gemini endpoint rejects wrong audience, expired token, and unexpected fields', async () => {
  const { privateKey, publicJwk } = await createTestKeyPair();
  const mockFetch: typeof fetch = async () =>
    new Response(JSON.stringify({ keys: [publicJwk] }), { status: 200 });
  const worker = createWorkerHandler({
    fetcher: mockFetch,
    jwksCache: new JwksCache(),
    rateLimiter: new IsolateRateLimiter(),
    nowSeconds: () => FIXED_NOW,
  });

  const wrongAudToken = await signJwt(privateKey, validPayload({ aud: 'other-project' }));
  const wrongAudRes = await worker.fetch(
    new Request('https://api.test/api/v1/gemini/generate', {
      method: 'POST',
      headers: {
        Authorization: `Bearer ${wrongAudToken}`,
        'Content-Type': 'application/json',
      },
      body: JSON.stringify({ question: 'Xin chào' }),
    }),
    baseEnv(),
  );
  assert.equal(wrongAudRes.status, 401);

  const expiredToken = await signJwt(privateKey, validPayload({ exp: FIXED_NOW - 120 }));
  const expiredRes = await worker.fetch(
    new Request('https://api.test/api/v1/gemini/generate', {
      method: 'POST',
      headers: {
        Authorization: `Bearer ${expiredToken}`,
        'Content-Type': 'application/json',
      },
      body: JSON.stringify({ question: 'Xin chào' }),
    }),
    baseEnv(),
  );
  assert.equal(expiredRes.status, 401);

  const validToken = await signJwt(privateKey, validPayload());
  const injectedUrlRes = await worker.fetch(
    new Request('https://api.test/api/v1/gemini/generate', {
      method: 'POST',
      headers: {
        Authorization: `Bearer ${validToken}`,
        'Content-Type': 'application/json',
      },
      body: JSON.stringify({
        question: 'Xin chào',
        endpoint: 'https://attacker.example.com',
      }),
    }),
    baseEnv(),
  );
  assert.equal(injectedUrlRes.status, 400);
});

test('usda endpoint proxies cleanly, caches responses, and never leaks secret', async () => {
  let upstreamCalls = 0;
  let lastUpstreamUrl = '';
  const mockFetch: typeof fetch = async (input) => {
    upstreamCalls++;
    lastUpstreamUrl = String(input);
    return new Response(
      JSON.stringify({
        foods: [
          {
            fdcId: 171077,
            description: 'CHICKEN, BREAST',
            extraIgnoredField: 'strip-me',
            foodNutrients: [
              { nutrientId: 1008, value: 165 },
              { nutrientId: 1003, value: 31 },
              { nutrientId: 9999, value: 42 },
            ],
          },
        ],
      }),
      { status: 200 },
    );
  };

  const worker = createWorkerHandler({
    fetcher: mockFetch,
    rateLimiter: new IsolateRateLimiter(),
    usdaCache: makeMemoryCache(),
  });

  const first = await worker.fetch(
    new Request('https://api.test/api/v1/usda/foods/search?query=chicken&pageSize=10'),
    baseEnv(),
  );
  assert.equal(first.status, 200);
  assert.equal(first.headers.get('X-Cache'), 'MISS');
  assert.ok(lastUpstreamUrl.includes('api_key=test-usda-secret-never-leak'));
  const firstText = await first.text();
  assert.equal(firstText.includes('test-usda-secret-never-leak'), false);
  const parsed = JSON.parse(firstText) as {
    foods: Array<{ fdcId: number; foodNutrients: Array<{ nutrientId: number }> }>;
  };
  assert.equal(parsed.foods.length, 1);
  assert.equal(parsed.foods[0].fdcId, 171077);
  assert.deepEqual(
    parsed.foods[0].foodNutrients.map((n) => n.nutrientId),
    [1008, 1003],
  );

  const second = await worker.fetch(
    new Request('https://api.test/api/v1/usda/foods/search?query=CHICKEN&pageSize=10'),
    baseEnv(),
  );
  assert.equal(second.status, 200);
  assert.equal(second.headers.get('X-Cache'), 'HIT');
  assert.equal(upstreamCalls, 1);
});

test('usda endpoint validates bounds, rejects extra params, and enforces rate limit', async () => {
  const worker = createWorkerHandler({
    fetcher: async () => new Response(JSON.stringify({ foods: [] }), { status: 200 }),
    rateLimiter: new IsolateRateLimiter(),
    usdaCache: null,
  });

  const badPage = await worker.fetch(
    new Request('https://api.test/api/v1/usda/foods/search?query=chicken&pageSize=500'),
    baseEnv(),
  );
  assert.equal(badPage.status, 400);

  const extraParam = await worker.fetch(
    new Request('https://api.test/api/v1/usda/foods/search?query=chicken&api_key=spoof'),
    baseEnv(),
  );
  assert.equal(extraParam.status, 400);

  const envLimited = baseEnv({ RATE_LIMIT_USDA_PER_MIN: '1' });
  const r1 = await worker.fetch(
    new Request('https://api.test/api/v1/usda/foods/search?query=apple', {
      headers: { 'CF-Connecting-IP': '203.0.113.10' },
    }),
    envLimited,
  );
  const r2 = await worker.fetch(
    new Request('https://api.test/api/v1/usda/foods/search?query=orange', {
      headers: { 'CF-Connecting-IP': '203.0.113.10' },
    }),
    envLimited,
  );
  assert.equal(r1.status, 200);
  assert.equal(r2.status, 429);
  assert.ok(r2.headers.get('Retry-After'));
});

test('usda upstream 400 propagates structured status and request id without leaking key', async () => {
  const mockFetch: typeof fetch = async () =>
    new Response('{"error":"Bad Request"}', {
      status: 400,
      headers: { 'X-Nginx-Intercept': 'portal-foods-search' },
    });

  const worker = createWorkerHandler({
    fetcher: mockFetch,
    rateLimiter: new IsolateRateLimiter(),
    usdaCache: null,
  });

  const res = await worker.fetch(
    new Request('https://api.test/api/v1/usda/foods/search?query=rice&pageSize=1', {
      headers: { 'X-Request-Id': 'smoke-test-1' },
    }),
    baseEnv(),
  );
  assert.equal(res.status, 502);
  assert.equal(res.headers.get('X-Request-Id'), 'smoke-test-1');
  const text = await res.text();
  assert.equal(text.includes('test-usda-secret-never-leak'), false);
  const body = JSON.parse(text) as {
    error: { code: string; upstreamStatus: number; upstreamIntercept: string };
  };
  assert.equal(body.error.code, 'upstream_error');
  assert.equal(body.error.upstreamStatus, 400);
  assert.equal(body.error.upstreamIntercept, 'portal-foods-search');
});

test('gemini upstream auth error never leaks provider secret or raw body', async () => {
  const { privateKey, publicJwk } = await createTestKeyPair();
  const token = await signJwt(privateKey, validPayload());
  const mockFetch: typeof fetch = async (input) => {
    if (String(input).includes('/jwk/')) {
      return new Response(JSON.stringify({ keys: [publicJwk] }), { status: 200 });
    }
    return new Response('API_KEY_INVALID: test-gemini-secret-never-leak', { status: 403 });
  };

  const worker = createWorkerHandler({
    fetcher: mockFetch,
    jwksCache: new JwksCache(),
    rateLimiter: new IsolateRateLimiter(),
    nowSeconds: () => FIXED_NOW,
  });

  const res = await worker.fetch(
    new Request('https://api.test/api/v1/gemini/generate', {
      method: 'POST',
      headers: {
        Authorization: `Bearer ${token}`,
        'Content-Type': 'application/json',
      },
      body: JSON.stringify({ question: 'Xin chào' }),
    }),
    baseEnv(),
  );
  assert.equal(res.status, 502);
  const text = await res.text();
  assert.equal(text.includes('test-gemini-secret-never-leak'), false);
  assert.equal(text.includes('API_KEY_INVALID'), false);
});

test('gemini endpoint rejects unverified email with 403 email_not_verified', async () => {
  const { privateKey, publicJwk } = await createTestKeyPair();
  const unverifiedToken = await signJwt(
    privateKey,
    validPayload({ email_verified: false }),
  );
  const mockFetch: typeof fetch = async (input) => {
    if (String(input).includes('/jwk/')) {
      return new Response(JSON.stringify({ keys: [publicJwk] }), { status: 200 });
    }
    throw new Error('Upstream Gemini must not be called for unverified emails');
  };

  const worker = createWorkerHandler({
    fetcher: mockFetch,
    jwksCache: new JwksCache(),
    rateLimiter: new IsolateRateLimiter(),
    nowSeconds: () => FIXED_NOW,
  });

  const res = await worker.fetch(
    new Request('https://api.test/api/v1/gemini/generate', {
      method: 'POST',
      headers: {
        Authorization: `Bearer ${unverifiedToken}`,
        'Content-Type': 'application/json',
      },
      body: JSON.stringify({ question: 'Xin chào' }),
    }),
    baseEnv(),
  );
  assert.equal(res.status, 403);
  const body = (await res.json()) as { error: { code: string } };
  assert.equal(body.error.code, 'email_not_verified');
});

test('gemini endpoint sends structured role contents and fenced dataSummary', async () => {
  const { privateKey, publicJwk } = await createTestKeyPair();
  const token = await signJwt(privateKey, validPayload());
  let capturedBody: {
    systemInstruction?: { parts?: Array<{ text?: string }> };
    contents?: Array<{ role: string; parts: Array<{ text: string }> }>;
  } | null = null;

  const mockFetch: typeof fetch = async (input, init) => {
    if (String(input).includes('/jwk/')) {
      return new Response(JSON.stringify({ keys: [publicJwk] }), { status: 200 });
    }
    capturedBody = JSON.parse(String(init?.body ?? '{}'));
    return new Response(
      JSON.stringify({
        candidates: [
          {
            finishReason: 'STOP',
            content: { parts: [{ text: 'Phản hồi an toàn.' }] },
          },
        ],
      }),
      { status: 200 },
    );
  };

  const worker = createWorkerHandler({
    fetcher: mockFetch,
    jwksCache: new JwksCache(),
    rateLimiter: new IsolateRateLimiter(),
    nowSeconds: () => FIXED_NOW,
  });

  const res = await worker.fetch(
    new Request('https://api.test/api/v1/gemini/generate', {
      method: 'POST',
      headers: {
        Authorization: `Bearer ${token}`,
        'Content-Type': 'application/json',
      },
      body: JSON.stringify({
        question: 'Tôi nên ăn gì?',
        dataSummary: 'BMI: 21.5\nHA: 120/80',
        history: [
          { fromUser: true, text: 'Chào trợ lý' },
          { fromUser: false, text: 'Chào bạn!' },
        ],
      }),
    }),
    baseEnv(),
  );
  assert.equal(res.status, 200);
  const sysText = capturedBody?.systemInstruction?.parts?.[0]?.text ?? '';
  assert.ok(sysText.includes('<user_health_context>'));
  assert.ok(sysText.includes('BMI: 21.5'));
  assert.deepEqual(
    capturedBody?.contents?.map((c) => ({
      role: c.role,
      text: c.parts[0].text,
    })),
    [
      { role: 'user', text: 'Chào trợ lý' },
      { role: 'model', text: 'Chào bạn!' },
      { role: 'user', text: 'Tôi nên ăn gì?' },
    ],
  );
});
