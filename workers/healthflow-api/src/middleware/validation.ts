import type { GeminiHistoryTurn, ValidatedGeminiRequest } from '../types.ts';

export const MAX_GEMINI_BODY_BYTES = 64 * 1024;
export const MAX_QUESTION_CHARS = 4000;
export const MAX_SUMMARY_CHARS = 16000;
export const MAX_HISTORY_TURNS = 6;
export const MAX_HISTORY_TURN_CHARS = 2000;

export const MAX_USDA_QUERY_CHARS = 120;
export const MIN_USDA_QUERY_CHARS = 2;
export const DEFAULT_USDA_PAGE_SIZE = 25;
export const MAX_USDA_PAGE_SIZE = 60;

const ALLOWED_GEMINI_FIELDS = new Set([
  'question',
  'dataSummary',
  'history',
  'completeResponse',
]);

const ALLOWED_USDA_QUERY_PARAMS = new Set(['query', 'pageSize']);

export class ValidationError extends Error {
  readonly code: string;
  readonly status: number;

  constructor(code: string, message: string, status = 400) {
    super(message);
    this.code = code;
    this.status = status;
  }
}

export async function readBoundedJson(
  request: Request,
  maxBytes: number,
): Promise<Record<string, unknown>> {
  const contentType = request.headers.get('Content-Type') ?? '';
  if (!contentType.toLowerCase().includes('application/json')) {
    throw new ValidationError(
      'invalid_content_type',
      'Content-Type must be application/json.',
      415,
    );
  }

  const declaredLength = request.headers.get('Content-Length');
  if (declaredLength !== null) {
    const parsedLength = Number.parseInt(declaredLength, 10);
    if (Number.isFinite(parsedLength) && parsedLength > maxBytes) {
      throw new ValidationError(
        'payload_too_large',
        `Request body exceeds ${maxBytes} bytes.`,
        413,
      );
    }
  }

  const rawText = await request.text();
  const actualBytes = new TextEncoder().encode(rawText).byteLength;
  if (actualBytes > maxBytes) {
    throw new ValidationError(
      'payload_too_large',
      `Request body exceeds ${maxBytes} bytes.`,
      413,
    );
  }

  let parsed: unknown;
  try {
    parsed = JSON.parse(rawText);
  } catch {
    throw new ValidationError('invalid_json', 'Malformed JSON body.');
  }

  if (parsed === null || typeof parsed !== 'object' || Array.isArray(parsed)) {
    throw new ValidationError('invalid_body', 'JSON body must be an object.');
  }
  return parsed as Record<string, unknown>;
}

export function validateGeminiPayload(
  body: Record<string, unknown>,
): ValidatedGeminiRequest {
  for (const key of Object.keys(body)) {
    if (!ALLOWED_GEMINI_FIELDS.has(key)) {
      throw new ValidationError(
        'unexpected_field',
        `Field "${key}" is not allowed.`,
      );
    }
  }

  if (typeof body.question !== 'string') {
    throw new ValidationError(
      'invalid_question',
      'Field "question" must be a non-empty string.',
    );
  }
  const question = body.question.trim();
  if (question.length === 0 || question.length > MAX_QUESTION_CHARS) {
    throw new ValidationError(
      'invalid_question',
      `Field "question" must be 1..${MAX_QUESTION_CHARS} characters.`,
    );
  }

  let dataSummary = '';
  if (body.dataSummary !== undefined) {
    if (typeof body.dataSummary !== 'string') {
      throw new ValidationError(
        'invalid_data_summary',
        'Field "dataSummary" must be a string.',
      );
    }
    if (body.dataSummary.length > MAX_SUMMARY_CHARS) {
      throw new ValidationError(
        'invalid_data_summary',
        `Field "dataSummary" must be at most ${MAX_SUMMARY_CHARS} characters.`,
      );
    }
    dataSummary = body.dataSummary.trim();
  }

  const history: GeminiHistoryTurn[] = [];
  if (body.history !== undefined) {
    if (!Array.isArray(body.history)) {
      throw new ValidationError(
        'invalid_history',
        'Field "history" must be an array.',
      );
    }
    if (body.history.length > MAX_HISTORY_TURNS) {
      throw new ValidationError(
        'invalid_history',
        `Field "history" supports at most ${MAX_HISTORY_TURNS} turns.`,
      );
    }
    for (const item of body.history) {
      if (item === null || typeof item !== 'object' || Array.isArray(item)) {
        throw new ValidationError(
          'invalid_history',
          'Each history item must be an object.',
        );
      }
      const turn = item as Record<string, unknown>;
      if (typeof turn.fromUser !== 'boolean' || typeof turn.text !== 'string') {
        throw new ValidationError(
          'invalid_history',
          'Each history item requires boolean "fromUser" and string "text".',
        );
      }
      const text = turn.text.trim();
      if (text.length > MAX_HISTORY_TURN_CHARS) {
        throw new ValidationError(
          'invalid_history',
          `History turn text must be at most ${MAX_HISTORY_TURN_CHARS} characters.`,
        );
      }
      if (text.length > 0) {
        history.push({ fromUser: turn.fromUser, text });
      }
    }
  }

  let completeResponse = false;
  if (body.completeResponse !== undefined) {
    if (typeof body.completeResponse !== 'boolean') {
      throw new ValidationError(
        'invalid_complete_response',
        'Field "completeResponse" must be a boolean.',
      );
    }
    completeResponse = body.completeResponse;
  }

  return { question, dataSummary, history, completeResponse };
}

export function validateUsdaSearchParams(url: URL): {
  query: string;
  pageSize: number;
} {
  for (const key of url.searchParams.keys()) {
    if (!ALLOWED_USDA_QUERY_PARAMS.has(key)) {
      throw new ValidationError(
        'unexpected_param',
        `Query parameter "${key}" is not allowed.`,
      );
    }
  }

  const rawQuery = (url.searchParams.get('query') ?? '').trim();
  if (
    rawQuery.length < MIN_USDA_QUERY_CHARS ||
    rawQuery.length > MAX_USDA_QUERY_CHARS
  ) {
    throw new ValidationError(
      'invalid_query',
      `Query parameter "query" must be ${MIN_USDA_QUERY_CHARS}..${MAX_USDA_QUERY_CHARS} characters.`,
    );
  }

  const rawPageSize = url.searchParams.get('pageSize');
  let pageSize = DEFAULT_USDA_PAGE_SIZE;
  if (rawPageSize !== null && rawPageSize.trim() !== '') {
    if (!/^\d+$/.test(rawPageSize.trim())) {
      throw new ValidationError(
        'invalid_page_size',
        'Query parameter "pageSize" must be a positive integer.',
      );
    }
    const parsed = Number.parseInt(rawPageSize.trim(), 10);
    if (parsed < 1 || parsed > MAX_USDA_PAGE_SIZE) {
      throw new ValidationError(
        'invalid_page_size',
        `Query parameter "pageSize" must be between 1 and ${MAX_USDA_PAGE_SIZE}.`,
      );
    }
    pageSize = parsed;
  }

  return { query: rawQuery, pageSize };
}
