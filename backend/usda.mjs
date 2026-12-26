import { createServer } from 'node:http';
import { loadEnvFile } from 'node:process';
import { createWorkerHandler } from '../workers/healthflow-api/src/index.ts';

// Run the same Worker locally without a Cloudflare account or extra packages.
export function usdaProxy(key, fetcher = fetch, settings = {}) {
  const worker = createWorkerHandler({ fetcher, usdaCache: null });
  const env = {
    USDA_API_KEY: key?.trim() || 'DEMO_KEY',
    GEMINI_API_KEY: settings.GEMINI_API_KEY,
    FIREBASE_PROJECT_ID: settings.FIREBASE_PROJECT_ID,
    ALLOWED_ORIGINS: settings.ALLOWED_ORIGINS,
    GEMINI_DEFAULT_MODEL: settings.GEMINI_DEFAULT_MODEL,
    RATE_LIMIT_GEMINI_PER_MIN: settings.RATE_LIMIT_GEMINI_PER_MIN,
    RATE_LIMIT_USDA_PER_MIN: settings.RATE_LIMIT_USDA_PER_MIN,
  };
  return createServer(async (req, res) => {
    try {
      const url = new URL(req.url, 'http://127.0.0.1');
      // Older local clients included dataType. The Worker fixes it server-side.
      if (url.pathname === '/api/usda/search') {
        url.pathname = '/api/v1/usda/foods/search';
        url.searchParams.delete('dataType');
      }
      const headers = new Headers();
      for (const name of [
        'authorization',
        'content-type',
        'origin',
        'x-forwarded-for',
        'x-request-id',
      ]) {
        if (req.headers[name]) headers.set(name, req.headers[name]);
      }
      const chunks = [];
      let size = 0;
      if (req.method === 'POST') {
        for await (const chunk of req) {
          size += chunk.length;
          if (size > 65536) return res.writeHead(413).end();
          chunks.push(chunk);
        }
      }
      const request = new Request(url, {
        method: req.method, headers,
        body: chunks.length ? Buffer.concat(chunks) : undefined,
      });
      const response = await worker.fetch(request, env);
      const body = Buffer.from(await response.arrayBuffer());
      res.writeHead(response.status, Object.fromEntries(response.headers));
      res.end(body);
    } catch {
      res.writeHead(502).end();
    }
  });
}

if (import.meta.main) {
  try {
    loadEnvFile(new URL('./.env', import.meta.url));
  } catch (error) {
    if (error.code !== 'ENOENT') throw error;
  }
  const key = process.env.USDA_API_KEY?.trim();
  if (!key && process.env.NODE_ENV === 'production') {
    console.error('Cần đặt USDA_API_KEY trên máy chủ khi triển khai.');
    process.exit(1);
  }
  const server = usdaProxy(key, fetch, process.env);
  server.on('error', error => {
    console.error(error.code === 'EADDRINUSE'
      ? 'Cổng đang được sử dụng. Kiểm tra proxy đã chạy hoặc đổi PORT.'
      : 'Không thể mở proxy: ' + error.code);
    process.exitCode = 1;
  });
  server.listen(Number(process.env.PORT || 8788), '127.0.0.1', () => {
    if (!key) console.warn('Chế độ thử nghiệm USDA có giới hạn lượt tra cứu.');
    console.log('HealthFlow Worker: http://127.0.0.1:' + server.address().port + '/health');
  });
}
