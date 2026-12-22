#!/usr/bin/env node
/**
 * Interactive configuration, validation, deployment, and live smoke-test wizard
 * for the HealthFlow Cloudflare Worker (`workers/healthflow-api`).
 *
 * Designed to run inside the `healthflow-api` container with:
 *   - `/repo` mounted to the HealthFlow repository root
 *   - `/cf-home` mounted to a persistent volume for `cf` auth credentials
 */

import { spawnSync } from 'node:child_process';
import fs from 'node:fs';
import path from 'node:path';
import readline from 'node:readline/promises';
import { stdin as input, stdout as output } from 'node:process';

const REPO_DIR = fs.existsSync('/repo/workers/healthflow-api/cloudflare.config.ts')
  ? '/repo'
  : path.resolve(process.cwd(), '../..');
const WORKER_DIR = path.join(REPO_DIR, 'workers', 'healthflow-api');
const CONFIG_PATH = path.join(WORKER_DIR, 'cloudflare.config.ts');
const DEV_VARS_PATH = path.join(WORKER_DIR, '.dev.vars');
const ENV_LOCAL_PATH = path.join(REPO_DIR, '.env.local.json');
const TEMP_SECRETS_PATH = '/tmp/.healthflow-cf-secrets.env';

const PROJECT_ID_RE = /^[a-z][a-z0-9-]{3,61}[a-z0-9]$/;
const PLACEHOLDER_RE = /^(replace-with|your-|example|<)/i;

const rl = readline.createInterface({ input, output });

function isPlaceholder(val) {
  return !val || PLACEHOLDER_RE.test(val.trim());
}

function parseDotenv(filePath) {
  if (!fs.existsSync(filePath)) return {};
  const result = {};
  for (const rawLine of fs.readFileSync(filePath, 'utf8').split(/\r?\n/)) {
    const line = rawLine.trim();
    if (!line || line.startsWith('#')) continue;
    const eq = line.indexOf('=');
    if (eq <= 0) continue;
    const key = line.slice(0, eq).trim();
    let val = line.slice(eq + 1).trim();
    if (
      (val.startsWith('"') && val.endsWith('"')) ||
      (val.startsWith("'") && val.endsWith("'"))
    ) {
      val = val.slice(1, -1);
    }
    result[key] = val;
  }
  return result;
}

function readConfigTextField(configSource, fieldName) {
  const re = new RegExp(`${fieldName}:\\s*bindings\\.text\\((["'])(.*?)\\1\\)`);
  const match = re.exec(configSource);
  return match ? match[2] : '';
}

function writeConfigTextField(configSource, fieldName, newValue) {
  const re = new RegExp(`(${fieldName}:\\s*bindings\\.text\\()(["']).*?\\2(\\))`);
  if (!re.test(configSource)) {
    throw new Error(`Khong tim thay truong ${fieldName} trong cloudflare.config.ts`);
  }
  return configSource.replace(re, `$1${JSON.stringify(newValue)}$3`);
}

async function promptValid(message, validateFn) {
  while (true) {
    const answer = (await rl.question(message)).trim();
    const err = validateFn(answer);
    if (!err) return answer;
    console.log(`  [SAI] ${err} Vui long nhap lai.`);
  }
}

function validateAllowedOrigins(raw) {
  if (!raw) return null;
  const parts = raw.split(',').map((s) => s.trim()).filter(Boolean);
  for (const origin of parts) {
    if (origin === '*') {
      return 'Khong duoc dung "*" cho ALLOWED_ORIGINS (ly do bao mat).';
    }
    try {
      const u = new URL(origin);
      if (u.protocol !== 'https:' && u.protocol !== 'http:') {
        return `Origin "${origin}" phai bat dau bang https:// hoac http://.`;
      }
      if (u.pathname !== '/' || u.search || u.hash) {
        return `Origin "${origin}" chi ghi scheme + host + port (khong ghi path).`;
      }
    } catch {
      return `Origin "${origin}" khong hop le.`;
    }
  }
  return null;
}

async function configureWorkerSettings(devVars) {
  let configSource = fs.readFileSync(CONFIG_PATH, 'utf8');
  const currentPid = readConfigTextField(configSource, 'FIREBASE_PROJECT_ID');
  const devPid = devVars.FIREBASE_PROJECT_ID?.trim() ?? '';
  const suggestedPid = !isPlaceholder(currentPid)
    ? currentPid
    : !isPlaceholder(devPid)
      ? devPid
      : '';

  console.log('\n--- Buoc 1: Cau hinh FIREBASE_PROJECT_ID & ALLOWED_ORIGINS ---');
  let projectId;
  if (suggestedPid && PROJECT_ID_RE.test(suggestedPid)) {
    const answer = (
      await rl.question(
        `FIREBASE_PROJECT_ID hien tai [${suggestedPid}] (Enter de giu nguyen, hoac nhap moi): `,
      )
    ).trim();
    projectId = answer || suggestedPid;
    while (!PROJECT_ID_RE.test(projectId) || isPlaceholder(projectId)) {
      console.log(
        '  [SAI] FIREBASE_PROJECT_ID chi gom chu thuong, so, dau gach ngang (5-63 ky tu).',
      );
      projectId = await promptValid('Nhap FIREBASE_PROJECT_ID: ', (v) =>
        PROJECT_ID_RE.test(v) && !isPlaceholder(v)
          ? null
          : 'Project ID khong hop le.',
      );
    }
  } else {
    console.log(
      '  (Lay tai Firebase Console -> Project settings -> General -> Project ID)',
    );
    projectId = await promptValid('Nhap FIREBASE_PROJECT_ID: ', (v) =>
      PROJECT_ID_RE.test(v) && !isPlaceholder(v)
        ? null
        : 'Bat buoc nhap FIREBASE_PROJECT_ID hop le (chi gom a-z, 0-9, dau "-").',
    );
  }

  const currentOrigins = readConfigTextField(configSource, 'ALLOWED_ORIGINS');
  const originsPrompt = currentOrigins
    ? `ALLOWED_ORIGINS cho Flutter Web [${currentOrigins}] (Enter=giu nguyen, "-"=xoa trong): `
    : 'ALLOWED_ORIGINS cho Flutter Web (bo trong + Enter neu chi dung app Android/iOS): ';
  let origins = currentOrigins;
  while (true) {
    const rawOrigins = (await rl.question(originsPrompt)).trim();
    const candidate = rawOrigins === '-' ? '' : (rawOrigins || currentOrigins);
    const err = validateAllowedOrigins(candidate);
    if (!err) {
      origins = candidate;
      break;
    }
    console.log(`  [SAI] ${err}`);
  }

  configSource = writeConfigTextField(configSource, 'FIREBASE_PROJECT_ID', projectId);
  configSource = writeConfigTextField(configSource, 'ALLOWED_ORIGINS', origins);
  fs.writeFileSync(CONFIG_PATH, configSource, 'utf8');

  // Sync container /app/cloudflare.config.ts if running with /repo mounted separately.
  const appConfigPath = path.join(process.cwd(), 'cloudflare.config.ts');
  if (appConfigPath !== CONFIG_PATH && fs.existsSync(appConfigPath)) {
    fs.writeFileSync(appConfigPath, configSource, 'utf8');
  }
  console.log(`  [OK] Da cap nhat FIREBASE_PROJECT_ID="${projectId}"`);
}

async function resolveSecret(name, devVars, validator) {
  const existing = devVars[name]?.trim() ?? '';
  if (existing && !isPlaceholder(existing) && !validator(existing)) {
    const reuse = (
      await rl.question(
        `Da tim thay ${name} trong .dev.vars (do dai ${existing.length}). Dung gia tri nay? [Y/n]: `,
      )
    )
      .trim()
      .toLowerCase();
    if (reuse === '' || reuse === 'y' || reuse === 'yes') {
      return existing;
    }
  }
  return promptValid(`Nhap ${name}: `, (v) => {
    if (!v || isPlaceholder(v)) return `${name} khong duoc de trong hoac la placeholder.`;
    if (/\s/.test(v)) return `${name} khong duoc chua khoang trang.`;
    return validator(v);
  });
}

async function collectSecrets(devVars) {
  console.log('\n--- Buoc 2: Chuan bi Secrets (chi gui len Cloudflare, khong commit Git) ---');
  const geminiKey = await resolveSecret('GEMINI_API_KEY', devVars, (v) =>
    v.length < 15 ? 'GEMINI_API_KEY qua ngan.' : null,
  );
  const usdaKey = await resolveSecret('USDA_API_KEY', devVars, (v) => {
    if (v.toUpperCase() === 'DEMO_KEY') {
      return 'Khong nen deploy DEMO_KEY len production; hay dung key FoodData Central rieng.';
    }
    return v.length < 10 ? 'USDA_API_KEY qua ngan.' : null;
  });

  const escapeDotenv = (v) => v.replaceAll('$', '\\$');
  const dotenvContent =
    `GEMINI_API_KEY=${escapeDotenv(geminiKey)}\n` +
    `USDA_API_KEY=${escapeDotenv(usdaKey)}\n`;
  fs.writeFileSync(TEMP_SECRETS_PATH, dotenvContent, { mode: 0o600 });
}

function runCf(args) {
  return spawnSync('cf', args, {
    cwd: process.cwd(),
    encoding: 'utf8',
    stdio: 'inherit',
  });
}

async function fetchSmoke(url, options = {}, retries = 1) {
  let lastErr;
  for (let attempt = 0; attempt <= retries; attempt++) {
    try {
      return await fetch(url, {
        ...options,
        signal: AbortSignal.timeout(15_000),
      });
    } catch (err) {
      lastErr = err;
      if (attempt < retries) {
        await new Promise((r) => setTimeout(r, 2000));
      }
    }
  }
  throw lastErr;
}

async function parseErrorSummary(res) {
  const raw = await res.text();
  try {
    const json = JSON.parse(raw);
    if (json && typeof json.error === 'object' && json.error) {
      return {
        code: String(json.error.code || 'unknown'),
        message: String(json.error.message || ''),
        upstreamStatus: json.error.upstreamStatus,
        upstreamIntercept: json.error.upstreamIntercept,
        raw: '',
      };
    }
  } catch {
    // Non-JSON response body.
  }
  return { code: 'unknown', message: raw.slice(0, 200), raw };
}

async function smokeTestDeployedWorker(baseUrl) {
  console.log(`\n--- Buoc 4: Kiem tra Worker live tai ${baseUrl} ---`);
  const runId = `smoke-${Date.now()}`;

  const healthRes = await fetchSmoke(`${baseUrl}/health`, {
    headers: { 'X-Request-Id': `${runId}-health` },
  });
  const healthBody = await healthRes.text();
  if (healthRes.status !== 200) {
    throw new Error(`/health tra ve HTTP ${healthRes.status}: ${healthBody}`);
  }
  console.log(`  [OK] GET /health -> 200 ${healthBody}`);

  let usdaRes = await fetchSmoke(
    `${baseUrl}/api/v1/usda/foods/search?query=rice&pageSize=1`,
    { headers: { 'X-Request-Id': `${runId}-usda` } },
  );
  if (usdaRes.status === 503) {
    await new Promise((r) => setTimeout(r, 3000));
    usdaRes = await fetchSmoke(
      `${baseUrl}/api/v1/usda/foods/search?query=rice&pageSize=1`,
      { headers: { 'X-Request-Id': `${runId}-usda-retry` } },
    );
  }

  if (usdaRes.status === 200) {
    console.log('  [OK] GET /api/v1/usda/foods/search -> 200');
  } else {
    const err = await parseErrorSummary(usdaRes);
    const reqId = usdaRes.headers.get('X-Request-Id') || `${runId}-usda`;
    const details = [
      `code=${err.code}`,
      err.upstreamStatus !== undefined ? `upstreamStatus=${err.upstreamStatus}` : null,
      err.upstreamIntercept ? `upstreamIntercept=${err.upstreamIntercept}` : null,
      `requestId=${reqId}`,
    ].filter(Boolean).join(', ');

    if (err.code === 'service_unconfigured' || err.code === 'upstream_auth_failed') {
      throw new Error(
        `/api/v1/usda/foods/search tra ve HTTP ${usdaRes.status} (${details}). Kiem tra secret USDA_API_KEY.`,
      );
    }
    console.warn(
      `  [CANH BAO] GET /api/v1/usda/foods/search -> HTTP ${usdaRes.status} (${details}).`,
    );
    console.warn(
      '             Worker DA deploy xong; loi nay den tu phia USDA/mang (KHONG phai do USDA_API_KEY bi tu choi).',
    );
  }

  const geminiRes = await fetchSmoke(`${baseUrl}/api/v1/gemini/generate`, {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
      'X-Request-Id': `${runId}-gemini`,
    },
    body: JSON.stringify({ question: 'test', dataSummary: '' }),
  });
  if (geminiRes.status !== 401) {
    const err = await parseErrorSummary(geminiRes);
    throw new Error(
      `POST /api/v1/gemini/generate (khong token) ky vong HTTP 401 nhung nhan ${geminiRes.status} (code=${err.code}): ${err.message}`,
    );
  }
  console.log('  [OK] POST /api/v1/gemini/generate (khong token) -> 401 auth_missing (secrets & project ID da hoat dong)');
}

function updateFlutterEnvFile(workerUrl) {
  let existing = {};
  if (fs.existsSync(ENV_LOCAL_PATH)) {
    try {
      existing = JSON.parse(fs.readFileSync(ENV_LOCAL_PATH, 'utf8'));
    } catch {
      existing = {};
    }
  }
  const updated = {
    HEALTHFLOW_API_BASE_URL: workerUrl,
    GOOGLE_WEB_CLIENT_ID:
      typeof existing.GOOGLE_WEB_CLIENT_ID === 'string'
        ? existing.GOOGLE_WEB_CLIENT_ID
        : '',
  };
  fs.writeFileSync(ENV_LOCAL_PATH, `${JSON.stringify(updated, null, 2)}\n`, 'utf8');
  console.log('  [OK] Da cap nhat .env.local.json (khong commit Git).');
}

async function main() {
  try {
    const devVars = parseDotenv(DEV_VARS_PATH);
    await configureWorkerSettings(devVars);
    await collectSecrets(devVars);

    console.log('\n--- Buoc 3: Kiem tra dry-run & Deploy len Cloudflare ---');
    const dryRun = runCf(['deploy', '--dry-run']);
    if (dryRun.status !== 0) {
      throw new Error('cf deploy --dry-run that bai.');
    }

    const deployRes = runCf(['deploy', '--secrets-file', TEMP_SECRETS_PATH]);
    if (deployRes.status !== 0) {
      throw new Error('cf deploy that bai.');
    }

    const workerUrl = await promptValid(
      '\nDan URL Worker vua duoc in ra o tren (vd https://healthflow-api.xxx.workers.dev): ',
      (v) => {
        if (!/^https:\/\/[a-z0-9.-]+$/i.test(v)) {
          return 'URL phai bat dau bang https:// va khong co dau "/" o cuoi.';
        }
        return null;
      },
    );

    await smokeTestDeployedWorker(workerUrl);

    const saveEnv = (
      await rl.question(
        `\nLuu "${workerUrl}" vao .env.local.json cho app Flutter? [Y/n]: `,
      )
    )
      .trim()
      .toLowerCase();
    if (saveEnv === '' || saveEnv === 'y' || saveEnv === 'yes') {
      updateFlutterEnvFile(workerUrl);
    }

    console.log('\n============================================================');
    console.log('HOAN TAT DEPLOY CLOUDFLARE WORKER (24/7)');
    console.log(`URL Worker : ${workerUrl}`);
    console.log('Chay Flutter voi Worker that:');
    console.log('  flutter run --dart-define-from-file=.env.local.json');
    console.log('============================================================\n');
  } finally {
    if (fs.existsSync(TEMP_SECRETS_PATH)) {
      fs.rmSync(TEMP_SECRETS_PATH, { force: true });
    }
    rl.close();
  }
}

main().catch((err) => {
  console.error(`\n[LOI] ${err instanceof Error ? err.message : String(err)}`);
  process.exit(1);
});
