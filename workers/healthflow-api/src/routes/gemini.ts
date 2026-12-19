import {
  AuthError,
  extractBearerToken,
  verifyFirebaseIdToken,
  type JwksCache,
} from '../middleware/authentication.ts';
import {
  getClientKey,
  parsePositiveInt,
  type IsolateRateLimiter,
} from '../middleware/rate_limit.ts';
import {
  MAX_GEMINI_BODY_BYTES,
  readBoundedJson,
  validateGeminiPayload,
  ValidationError,
} from '../middleware/validation.ts';
import type { ValidatedGeminiRequest, WorkerEnv } from '../types.ts';
import {
  errorResponse,
  fetchWithTimeout,
  jsonResponse,
} from '../utils/http.ts';

const GEMINI_API_BASE =
  'https://generativelanguage.googleapis.com/v1beta/models';
const GEMINI_TIMEOUT_MS = 20_000;
const RATE_LIMIT_WINDOW_MS = 60_000;
const DEFAULT_GEMINI_LIMIT_PER_MIN = 15;

const ALLOWED_MODELS = new Set([
  'gemini-3-flash-preview',
  'gemini-3.1-flash-lite-preview',
  'gemini-2.5-flash',
]);

const DEFAULT_MODEL_FALLBACKS = [
  'gemini-3-flash-preview',
  'gemini-3.1-flash-lite-preview',
  'gemini-2.5-flash',
];

const SYSTEM_INSTRUCTION =
  'Bạn là trợ lý sức khỏe của ứng dụng HealthFlow. ' +
  'Trả lời bằng tiếng Việt, thân thiện và dễ hiểu. ' +
  'Phải trả lời đầy đủ tất cả các ý trong câu hỏi. ' +
  'Ưu tiên ngắn gọn, nhưng không bỏ sót nội dung. ' +
  'Với câu hỏi nhiều ý, có thể trả lời khoảng 250-350 từ. ' +
  'Chia nội dung thành các mục rõ ràng khi cần. ' +
  'Có thể dùng chữ in đậm và danh sách để dễ đọc. ' +
  'Nếu câu hỏi yêu cầu định dạng riêng thì tuân theo định dạng đó. ' +
  'Với câu hỏi kiến thức chung, giải thích bằng kiến thức phổ thông. ' +
  'Khi nhận xét chỉ số cá nhân, chỉ dựa trên dữ liệu được cung cấp. ' +
  'Nếu thiếu dữ liệu thì nói rõ là thiếu. ' +
  'Không tự tạo số liệu sức khỏe. ' +
  'Không chẩn đoán bệnh, kê đơn hay hướng dẫn dùng thuốc. ' +
  'Khi số liệu bất thường hoặc người dùng lo lắng, khuyên gặp bác sĩ. ' +
  'Nếu có dấu hiệu nguy hiểm như đau ngực, khó thở, ngất, ' +
  'yếu liệt, khuyên gọi cấp cứu 115 ngay. ' +
  'Luôn nhắc thông tin y khoa chỉ mang tính tham khảo. ' +
  'Hoàn thành đầy đủ câu trả lời trước khi kết thúc.';

export interface GeminiHandlerDeps {
  fetcher?: typeof fetch;
  rateLimiter: IsolateRateLimiter;
  jwksCache?: JwksCache;
  nowSeconds?: () => number;
}

export function buildCandidateModels(configuredDefault?: string): string[] {
  const primary = configuredDefault?.trim();
  const candidates: string[] = [];
  if (primary && ALLOWED_MODELS.has(primary)) {
    candidates.push(primary);
  }
  for (const model of DEFAULT_MODEL_FALLBACKS) {
    if (!candidates.includes(model)) {
      candidates.push(model);
    }
  }
  return candidates;
}

export function buildUserPrompt(payload: ValidatedGeminiRequest): string {
  const lines: string[] = [];
  if (payload.dataSummary.length > 0) {
    lines.push(`Số liệu sức khỏe của người dùng:\n${payload.dataSummary}\n`);
  }
  if (payload.history.length > 0) {
    lines.push('Hội thoại gần đây:');
    for (const turn of payload.history) {
      lines.push(`${turn.fromUser ? 'Người dùng' : 'Trợ lý'}: ${turn.text}`);
    }
    lines.push('');
  }
  lines.push(`Câu hỏi mới của người dùng: ${payload.question}`);
  return lines.join('\n');
}

export function normalizeGeminiText(raw: string): string {
  return raw
    .replace(/^\s*#{1,6}[ \t]+/gm, '')
    .replace(/^[ \t]*[-*][ \t]+/gm, '• ')
    .replace(/\*\*([^\n]+?)\*\*/g, '$1')
    .replace(/\*([^*\n]+)\*/g, '$1')
    .trim();
}

export async function handleGeminiGenerate(
  request: Request,
  env: WorkerEnv,
  headers: Headers,
  deps: GeminiHandlerDeps,
): Promise<Response> {
  if (request.method !== 'POST') {
    const next = new Headers(headers);
    next.set('Allow', 'POST, OPTIONS');
    return errorResponse(
      'method_not_allowed',
      'Use POST for /api/v1/gemini/generate.',
      405,
      next,
    );
  }

  const apiKey = env.GEMINI_API_KEY?.trim() ?? '';
  const projectId = env.FIREBASE_PROJECT_ID?.trim() ?? '';
  if (!apiKey || !projectId) {
    return errorResponse(
      'service_unconfigured',
      'AI proxy service is not configured on the server.',
      503,
      headers,
    );
  }

  let uid: string;
  try {
    const token = extractBearerToken(request.headers.get('Authorization'));
    const user = await verifyFirebaseIdToken(token, {
      projectId,
      fetcher: deps.fetcher,
      jwksCache: deps.jwksCache,
      nowSeconds: deps.nowSeconds,
    });
    uid = user.uid;
  } catch (err) {
    if (err instanceof AuthError) {
      return errorResponse(err.code, err.message, err.status, headers);
    }
    return errorResponse(
      'auth_failed',
      'Authentication verification failed.',
      401,
      headers,
    );
  }

  const limit = parsePositiveInt(
    env.RATE_LIMIT_GEMINI_PER_MIN,
    DEFAULT_GEMINI_LIMIT_PER_MIN,
  );
  const ipDecision = deps.rateLimiter.check(
    getClientKey(request, 'gemini-ip'),
    limit,
    RATE_LIMIT_WINDOW_MS,
  );
  const userDecision = deps.rateLimiter.check(
    `gemini-uid:${uid}`,
    limit,
    RATE_LIMIT_WINDOW_MS,
  );
  if (!ipDecision.allowed || !userDecision.allowed) {
    const retryAfter = Math.max(
      ipDecision.retryAfterSeconds,
      userDecision.retryAfterSeconds,
    );
    const next = new Headers(headers);
    next.set('Retry-After', String(retryAfter));
    return errorResponse(
      'rate_limited',
      'Too many AI requests. Please retry shortly.',
      429,
      next,
      { retryAfterSeconds: retryAfter },
    );
  }

  let payload: ValidatedGeminiRequest;
  try {
    const rawBody = await readBoundedJson(request, MAX_GEMINI_BODY_BYTES);
    payload = validateGeminiPayload(rawBody);
  } catch (err) {
    if (err instanceof ValidationError) {
      return errorResponse(err.code, err.message, err.status, headers);
    }
    return errorResponse('invalid_request', 'Invalid request payload.', 400, headers);
  }

  const upstreamBody = JSON.stringify({
    systemInstruction: {
      parts: [{ text: SYSTEM_INSTRUCTION }],
    },
    contents: [
      {
        role: 'user',
        parts: [{ text: buildUserPrompt(payload) }],
      },
    ],
    generationConfig: {
      temperature: 0.4,
      maxOutputTokens: payload.completeResponse ? 4096 : 700,
    },
  });

  const fetcher = deps.fetcher ?? fetch;
  const models = buildCandidateModels(env.GEMINI_DEFAULT_MODEL);
  let sawRateLimit = false;
  let sawTimeout = false;

  for (const model of models) {
    const upstreamUrl = `${GEMINI_API_BASE}/${encodeURIComponent(model)}:generateContent`;
    try {
      const upstreamRes = await fetchWithTimeout(
        upstreamUrl,
        {
          method: 'POST',
          headers: {
            'Content-Type': 'application/json',
            'x-goog-api-key': apiKey,
          },
          body: upstreamBody,
        },
        GEMINI_TIMEOUT_MS,
        fetcher,
      );

      if (upstreamRes.status === 429) {
        sawRateLimit = true;
        continue;
      }
      if (
        upstreamRes.status === 400 ||
        upstreamRes.status === 401 ||
        upstreamRes.status === 403
      ) {
        console.error(
          JSON.stringify({
            event: 'gemini_upstream_rejected',
            model,
            status: upstreamRes.status,
          }),
        );
        return errorResponse(
          'upstream_rejected',
          'AI provider rejected the request configuration.',
          502,
          headers,
        );
      }
      if (!upstreamRes.ok) {
        console.warn(
          JSON.stringify({
            event: 'gemini_upstream_error',
            model,
            status: upstreamRes.status,
          }),
        );
        continue;
      }

      const data = (await upstreamRes.json()) as {
        candidates?: Array<{
          finishReason?: string;
          content?: { parts?: Array<{ text?: unknown }> };
        }>;
      };
      const first = Array.isArray(data.candidates)
        ? data.candidates[0]
        : undefined;
      if (!first) continue;

      const finishReason =
        typeof first.finishReason === 'string' ? first.finishReason : 'UNKNOWN';
      if (payload.completeResponse && finishReason !== 'STOP') {
        continue;
      }

      const parts = first.content?.parts;
      if (!Array.isArray(parts)) continue;

      const joined = parts
        .map((p) => (typeof p?.text === 'string' ? p.text : ''))
        .join('');
      const text = normalizeGeminiText(joined);
      if (text.length > 0) {
        return jsonResponse({ text, model, finishReason }, 200, headers);
      }
    } catch (err) {
      if (err instanceof Error && err.name === 'AbortError') {
        sawTimeout = true;
      } else {
        console.warn(
          JSON.stringify({
            event: 'gemini_upstream_exception',
            model,
            errorName: err instanceof Error ? err.name : 'UnknownError',
          }),
        );
      }
    }
  }

  if (sawRateLimit) {
    return errorResponse(
      'upstream_rate_limited',
      'AI provider rate limit reached. Please try again later.',
      429,
      headers,
    );
  }
  if (sawTimeout) {
    return errorResponse(
      'upstream_timeout',
      'AI provider timed out. Please try again later.',
      504,
      headers,
    );
  }
  return errorResponse(
    'upstream_unavailable',
    'AI provider is temporarily unavailable.',
    502,
    headers,
  );
}
