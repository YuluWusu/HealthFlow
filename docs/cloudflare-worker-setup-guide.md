# Hướng dẫn dựng & chạy Cloudflare Worker API Proxy (`healthflow-api`) bằng Cloudflare CLI (`cf`)

Tài liệu này hướng dẫn từng bước để người khác có thể **tạo mới từ đầu** hoặc **triển khai trực tiếp** Cloudflare Worker giống hệt `workers/healthflow-api/` của dự án **HealthFlow**, sử dụng **Cloudflare CLI chính thức (`cf`)**, nạp secrets an toàn, kiểm thử cục bộ, deploy lên Cloudflare và kết nối chạy được với ứng dụng Flutter.

> **Mục tiêu bảo mật:** `GEMINI_API_KEY` và `USDA_API_KEY` chỉ nằm trên Cloudflare Worker (dạng encrypted secret) hoặc file cục bộ không commit (`.dev.vars`), **tuyệt đối không nhúng** vào mã nguồn hay file cài đặt Flutter.

---

## 1. Kiến trúc & các endpoint của Worker

Worker `healthflow-api` cung cấp đúng 3 endpoint cố định (mọi đường dẫn khác trả `404`, sai HTTP method trả `405`):

| Method | Path | Xác thực | Chức năng chính |
|---|---|---|---|
| `GET` | `/health` | Công khai | Kiểm tra Worker sống (`{ "status": "ok", "service": "healthflow-api" }`) |
| `GET` | `/api/v1/usda/foods/search?query=...&pageSize=25` | Công khai (có validate + rate limit + cache 6 giờ) | Chuẩn hóa `query` (`2..120` ký tự), giới hạn `pageSize` (`1..60`), chỉ giữ 11 `nutrientId` cần thiết, gắn `USDA_API_KEY` phía server |
| `POST` | `/api/v1/gemini/generate` | Bắt buộc `Authorization: Bearer <Firebase ID Token>` | Xác minh chữ ký RS256 qua Google JWKS (`iss`, `aud = FIREBASE_PROJECT_ID`, `exp`, `iat`, `sub`), giới hạn body `64 KiB`, fallback model server-side (`gemini-3-flash-preview` → `gemini-3.1-flash-lite-preview` → `gemini-2.5-flash`), trả `{ text, model, finishReason }` |

---

## 2. Chuẩn bị trước khi bắt đầu

1. **Tài khoản Cloudflare** (gói **Free** đã chạy được Workers, Workers Cache API và Worker Secrets).
2. **Node.js `>= 22.6.0`** và **npm** (cần cờ `--experimental-strip-types` để chạy trực tiếp file `.ts` test với `node --test`) — *hoặc dùng **Podman/Docker** với `workers/healthflow-api/Dockerfile` nếu không muốn cài Node/`cf` lên máy host*.
3. **3 thông tin cấu hình cần có sẵn:**
   - **`FIREBASE_PROJECT_ID`**: Lấy tại *Firebase Console → Project settings → General → Project ID* (phải **trùng** với dự án Firebase đang gắn vào app Flutter trong `lib/firebase_options.dart` / `google-services.json`).
   - **`GEMINI_API_KEY`**: Lấy từ Google AI Studio.
   - **`USDA_API_KEY`**: Lấy từ FoodData Central (`https://fdc.nal.usda.gov/api-key-signup.html`).

---

## 3. Cài đặt Cloudflare CLI (`cf`)

Cài đặt toàn cục bằng npm:

```bash
npm install --global cf@latest
```

Kiểm tra cài đặt:

```bash
cf --version
```

> **Không muốn cài lên máy thật?** Dùng script tự động **[workers/healthflow-api/deploy-worker.bat](../workers/healthflow-api/deploy-worker.bat)** (tự động ưu tiên **Docker**, fallback sang **Podman** nếu máy chưa cài Docker; chạy tốt cả khi click đúp hoặc gọi `.\workers\healthflow-api\deploy-worker.bat` từ PowerShell/CMD). Hoặc tự build thủ công từ `workers/healthflow-api/Dockerfile` (`node:22-slim` + `ca-certificates` + `cf`):
> ```powershell
> podman build -t localhost/healthflow-api:latest workers/healthflow-api
> ```
> *(Lưu ý: `workerd` yêu cầu glibc nên `Dockerfile` dùng `node:22-slim` kèm `ca-certificates`, không dùng Alpine musl.)*

---

## 4. Cách A — Tạo Worker mới hoàn toàn từ đầu giống y hệt bằng `cf`

Dùng phần này nếu bạn muốn **tự khởi tạo một dự án Worker mới** trên tài khoản của mình bằng `cf init` (nếu muốn deploy thẳng code có sẵn trong repo HealthFlow, chuyển sang **Mục 5**).

### Bước 4.1: Khởi tạo dự án bằng `cf init`

```bash
cf init healthflow-api --package-manager npm
cd healthflow-api
```

### Bước 4.2: Cấu trúc thư mục chuẩn

Tổ chức mã nguồn theo đúng cấu trúc đang dùng trong repo `workers/healthflow-api/`:

```text
healthflow-api/
├── src/
│   ├── index.ts                      # Router chính & security headers / CORS
│   ├── types.ts                      # Kiểu WorkerEnv, payload & response
│   ├── routes/
│   │   ├── gemini.ts                 # POST /api/v1/gemini/generate
│   │   └── usda.ts                   # GET  /api/v1/usda/foods/search
│   ├── middleware/
│   │   ├── authentication.ts         # Xác thực Firebase ID token RS256 + JWKS cache
│   │   ├── validation.ts             # Kiểm tra JSON 64 KiB, trường lạ, query USDA
│   │   └── rate_limit.ts             # IsolateRateLimiter (sliding window theo IP/UID)
│   └── utils/
│       └── http.ts                   # jsonResponse, errorResponse, fetchWithTimeout, base64url
├── test/
│   └── worker.test.ts                # Unit test chạy bằng node --test
├── cloudflare.config.ts              # Cấu hình Worker bằng cf/config (typed)
├── tsconfig.json                     # Include src, test, cloudflare.config.ts, .cloudflare/types
├── package.json
├── .dev.vars.example
└── .gitignore
```

### Bước 4.3: Cấu hình `cloudflare.config.ts` dùng `cf/config`

File `cloudflare.config.ts` sử dụng `defineConfig` và `bindings` từ `cf/config` kèm import attribute `with { type: "cf-worker" }`:

```ts
import { bindings, defineConfig } from "cf/config";
import * as entrypoint from "./src/index.ts" with { type: "cf-worker" };

export default defineConfig({
  worker: {
    name: "healthflow-api",
    entrypoint,
    compatibilityDate: "2026-12-08",
    env: {
      // Biến cấu hình không bí mật — ĐIỀN FIREBASE_PROJECT_ID của bạn trước khi deploy
      FIREBASE_PROJECT_ID: bindings.text("<your-firebase-project-id>"),
      ALLOWED_ORIGINS: bindings.text(""),
      GEMINI_DEFAULT_MODEL: bindings.text("gemini-3-flash-preview"),
      RATE_LIMIT_GEMINI_PER_MIN: bindings.text("15"),
      RATE_LIMIT_USDA_PER_MIN: bindings.text("30"),

      // Secrets: KHÔNG BAO GIỜ điền giá trị thật vào file này
      GEMINI_API_KEY: bindings.secret(),
      USDA_API_KEY: bindings.secret(),
    },
  },
});
```

### Bước 4.4: Cấu hình `package.json`, `tsconfig.json` và sinh type bằng `cf`

1. Đảm bảo `package.json` có `"type": "module"`, `"engines": { "node": ">=22.19.0" }`, devDependencies (`@cloudflare/workers-types`, `@types/node`, `cf`, `typescript`, `wrangler`) và các scripts:
   ```json
   "scripts": {
     "dev": "cf dev",
     "types": "cf workers types",
     "test": "node --experimental-strip-types --test test/worker.test.ts",
     "typecheck": "cf workers types && tsc --noEmit",
     "check": "npm run typecheck && npm test",
     "deploy:dry-run": "cf deploy --dry-run",
     "deploy": "cf deploy"
   }
   ```
   *(Lưu ý: `cf@^1.2.0` gọi dev-server/bundler từ `package.json` — dùng `wrangler` cho Worker thuần TypeScript hoặc `@cloudflare/vite-plugin` + `vite` nếu dùng Vite — và `cloudflare.config.ts` import `"cf/config"` nên cần có `cf` và `wrangler` trong `devDependencies`.)*
2. Đảm bảo `tsconfig.json` bật `"allowImportingTsExtensions": true`, `"noEmit": true`, và include cả `.cloudflare/types/**/*.d.ts`:
   ```json
   {
     "compilerOptions": {
       "target": "ES2022",
       "module": "ESNext",
       "moduleResolution": "bundler",
       "lib": ["ES2022"],
       "types": ["@cloudflare/workers-types", "node"],
       "strict": true,
       "noEmit": true,
       "allowImportingTsExtensions": true,
       "isolatedModules": true,
       "skipLibCheck": true,
       "forceConsistentCasingInFileNames": true
     },
     "include": [
       "src/**/*.ts",
       "test/**/*.ts",
       "cloudflare.config.ts",
       ".cloudflare/types/**/*.d.ts"
     ]
   }
   ```
3. Cài dependencies và sinh binding types cho `cf/config`:
   ```bash
   npm install
   cf workers types
   ```
4. Sao chép các file trong `src/` và `test/worker.test.ts` từ `workers/healthflow-api/` của repo này vào thư mục dự án mới, sau đó tiếp tục từ **Bước 5.2**.

---

## 5. Cách B — Triển khai trực tiếp từ repo `workers/healthflow-api/` (Nhanh nhất)

### Bước 5.1: Cài đặt dependencies & chạy kiểm tra offline

```bash
cd workers/healthflow-api
npm install
cf workers types
npm run check
```

Lệnh `npm run check` chạy `tsc --noEmit` và toàn bộ unit tests trong `test/worker.test.ts` (không cần tài khoản Cloudflare hay Internet).

### Bước 5.2: Tạo file `.dev.vars` để chạy thử cục bộ

```bash
cp .dev.vars.example .dev.vars
```

Mở `.dev.vars` (file này đã nằm trong `.gitignore`, **không bao giờ commit**) và điền giá trị thật của bạn:

```env
GEMINI_API_KEY=AIza...your-gemini-key
USDA_API_KEY=your-usda-key
FIREBASE_PROJECT_ID=your-firebase-project-id
ALLOWED_ORIGINS=http://localhost:8080
GEMINI_DEFAULT_MODEL=gemini-3-flash-preview
RATE_LIMIT_GEMINI_PER_MIN=15
RATE_LIMIT_USDA_PER_MIN=30
```

### Bước 5.3: Chạy Worker cục bộ bằng `cf dev`

```bash
cf dev
```

Mặc định `cf dev` mở server tại `http://127.0.0.1:8787` (hoặc `cf dev --ip 0.0.0.0` nếu chạy qua container/máy ảo).

Kiểm tra nhanh trong terminal khác:

```bash
# 1. Health check (kỳ vọng HTTP 200)
curl http://127.0.0.1:8787/health

# 2. Tra cứu USDA (kỳ vọng HTTP 200, JSON chứa mảng "foods")
curl "http://127.0.0.1:8787/api/v1/usda/foods/search?query=chicken%20breast&pageSize=3"

# 3. Gọi Gemini không có token (kỳ vọng HTTP 401 {"error":{"code":"auth_missing",...}})
curl -X POST http://127.0.0.1:8787/api/v1/gemini/generate \
  -H "Content-Type: application/json" \
  -d "{\"question\":\"BMI la gi?\",\"dataSummary\":\"\"}"
```

> **Ghi chú:** Repo còn có thêm runner Node thuần tại `backend/usda.mjs` (`node backend/usda.mjs`, cổng `8788`) dành cho người chỉ muốn test local mà không cài `cf`. Xem thêm `backend/README.md`.

---

## 6. Đăng nhập, Deploy lên Cloudflare & Nạp Secrets bằng `cf` CLI

### Bước 6.1: Điền `FIREBASE_PROJECT_ID` trước khi deploy

Mở `workers/healthflow-api/cloudflare.config.ts` và kiểm tra dòng:

```ts
FIREBASE_PROJECT_ID: bindings.text(""),
```

**Bắt buộc** thay `""` bằng Project ID Firebase thật của bạn (ví dụ `"healthflow-12345"`). Nếu để trống, Worker vẫn deploy được nhưng mọi yêu cầu tới `POST /api/v1/gemini/generate` sẽ trả **HTTP 503 (`service_unconfigured`)**.

> Nếu chạy thêm bản **Flutter Web**, điền thêm danh sách origin (cách nhau bằng dấu phẩy, không dùng `*`) vào `ALLOWED_ORIGINS`, ví dụ:
> `ALLOWED_ORIGINS: bindings.text("https://your-user.github.io")`
> (Ứng dụng Android/iOS không bị ràng buộc CORS bởi `ALLOWED_ORIGINS`.)

### Bước 6.2: Đăng nhập Cloudflare CLI

Chạy trên máy có trình duyệt:

```bash
cf auth login
```

Làm theo link và mã xác nhận trên trình duyệt để cấp quyền cho `cf`.  
*(Với môi trường headless/CI/container, đặt biến môi trường `CLOUDFLARE_API_TOKEN` và `CLOUDFLARE_ACCOUNT_ID`.)*

### Bước 6.3: Kiểm tra thử (`--dry-run`) và Deploy

```bash
cd workers/healthflow-api
cf deploy --dry-run
cf deploy
```

Sau khi `cf deploy` thành công, ghi lại URL công khai của Worker mà CLI in ra, có dạng:

```text
https://healthflow-api.<your-subdomain>.workers.dev
```

*(Nếu cần đổi tên Worker để tránh trùng subdomain trên tài khoản khác hoặc đặt tên riêng, sửa trường `name` trong `cloudflare.config.ts` trước khi deploy, và nhớ truyền cùng `--worker <tên>` ở bước nạp secrets bên dưới.)*

### Bước 6.4: Nạp 2 Secrets bắt buộc lên Cloudflare

Chạy lần lượt hoặc gộp chung lúc deploy bằng `--secrets-file`:

```bash
# Cách 1 (khuyên dùng): Nạp cả 2 secret cùng lúc với cf deploy
# (tạo file tạm chỉ chứa GEMINI_API_KEY=... và USDA_API_KEY=..., sau đó xóa ngay)
cf deploy --secrets-file .secrets.env

# Cách 2: Cập nhật từng secret sau khi deploy
cf workers secrets update GEMINI_API_KEY --worker healthflow-api
cf workers secrets update USDA_API_KEY --worker healthflow-api
```

> **Lưu ý:** Có thể dùng `cf workers secrets list --worker healthflow-api` hoặc vào **Cloudflare Dashboard → Workers & Pages → `healthflow-api` → Settings → Variables and Secrets** để xác nhận **cả hai** secret `GEMINI_API_KEY` và `USDA_API_KEY` đều tồn tại cùng lúc. Nếu cần đổi hàng loạt, dùng `cf workers secrets bulk-edit --worker healthflow-api`.

### Bước 6.5: Kiểm tra Worker sau khi deploy lên Cloudflare

Thay `<your-subdomain>` bằng subdomain thật của bạn:

```bash
curl https://healthflow-api.<your-subdomain>.workers.dev/health
curl "https://healthflow-api.<your-subdomain>.workers.dev/api/v1/usda/foods/search?query=rice&pageSize=3"
curl -X POST https://healthflow-api.<your-subdomain>.workers.dev/api/v1/gemini/generate \
  -H "Content-Type: application/json" \
  -d "{\"question\":\"test\",\"dataSummary\":\"\"}"
```

Kết quả đạt chuẩn:
- `/health` → `200 OK` với `{"status":"ok","service":"healthflow-api"}`.
- `/api/v1/usda/foods/search?query=rice&pageSize=3` → `200 OK` với JSON `{"foods":[...]}` (không có `503 service_unconfigured`).
- `/api/v1/gemini/generate` (không có Bearer token) → `401 Unauthorized` với `{"error":{"code":"auth_missing",...}}` (chứng tỏ `GEMINI_API_KEY` và `FIREBASE_PROJECT_ID` đã được nhận, không bị `503`).

---

## 7. Kết nối Worker với ứng dụng Flutter (`HealthFlow`)

Tại thư mục gốc của repo Flutter:

1. Tạo file `.env.local.json` từ mẫu (`.env.local.json` đã được `.gitignore` loại trừ):
   ```bash
   cp .env.example.json .env.local.json
   ```
2. Điền URL Worker vừa deploy (chỉ điền **base URL**, không thêm `/api/...` và không để dấu `/` dư ở cuối):
   ```json
   {
     "HEALTHFLOW_API_BASE_URL": "https://healthflow-api.<your-subdomain>.workers.dev",
     "GOOGLE_WEB_CLIENT_ID": ""
   }
   ```
3. Chạy hoặc build app Flutter:
   ```bash
   # Chạy debug với Worker thật trên Cloudflare
   flutter run --dart-define-from-file=.env.local.json

   # Build APK release
   flutter build apk --release --dart-define-from-file=.env.local.json
   ```
4. **Điều kiện hoạt động trong app:**
   - **USDA Food Search:** hoạt động ngay khi `HEALTHFLOW_API_BASE_URL` hợp lệ (ở chế độ debug trên máy nếu bỏ trống URL, `ApiConfig.usdaBaseUrl` tự fallback về `http://127.0.0.1:8788` hoặc `http://10.0.2.2:8788` cho Android Emulator; bản release **bắt buộc** `https://`).
   - **Gemini AI Coach / Health Explanation:** yêu cầu cả `HEALTHFLOW_API_BASE_URL` hợp lệ **và** người dùng đã đăng nhập **Firebase Auth** (vì `RemoteCoachService` gửi Firebase ID token qua header `Authorization: Bearer <token>`). Nếu chưa đăng nhập hoặc mất mạng, app tự động giữ nguyên trợ lý đánh giá offline.

---

## 8. Chạy & Deploy bằng Docker / Podman Container (Không cần cài Node/`cf` lên Windows)

### Cách nhanh nhất (1-click / PowerShell / CMD):
Click đúp vào **[workers/healthflow-api/deploy-worker.bat](../workers/healthflow-api/deploy-worker.bat)** (hoặc chạy `.\workers\healthflow-api\deploy-worker.bat` trong PowerShell/CMD). Script sẽ tự động:
1. Ưu tiên dùng **Docker** (`docker info`); nếu chưa có Docker sẽ tự fallback sang **Podman** (tự khởi động machine nếu đang tắt).
2. Build image và chạy kiểm tra offline (`cf workers types && tsc --noEmit && node --test`).
3. Xác thực Cloudflare (ưu tiên mở link OAuth trên trình duyệt web với `cf auth login --no-browser --no-use-keyring`, hoặc cho phép nhập `CLOUDFLARE_API_TOKEN`).
4. Kiểm tra và bắt nhập đúng định dạng `FIREBASE_PROJECT_ID`, `ALLOWED_ORIGINS`, `GEMINI_API_KEY`, `USDA_API_KEY`.
5. Chạy `cf deploy --dry-run` → `cf deploy --secrets-file ...`, kiểm tra live 3 endpoint (`/health`, `/api/v1/usda/foods/search`, `/api/v1/gemini/generate`), tạo/cập nhật `.env.local.json` cho Flutter, và tự dọn sạch container/image tạm (`healthflow-api:latest`, `node:22-slim` nếu không dùng chung) sau khi deploy thành công.

### Hoặc chạy thủ công từ thư mục gốc repo (thay `docker` bằng `podman` nếu dùng Podman):

```powershell
# 1. Build image gọn nhẹ (node:22-slim + ca-certificates + cf)
docker build -t healthflow-api:latest workers/healthflow-api

# 2. Chạy typecheck + unit tests
docker run --rm healthflow-api:latest

# 3. Chạy dev server cục bộ tại http://127.0.0.1:8787
docker run --rm -it -p 8787:8787 `
  -v "${PWD}/workers/healthflow-api/.dev.vars:/app/.dev.vars:ro" `
  healthflow-api:latest cf dev --ip 0.0.0.0

# 4. Đăng nhập OAuth (in link + mở trình duyệt, lưu vào volume healthflow-cf-auth)
docker run --rm -it `
  -v healthflow-cf-auth:/cf-home -e HOME=/cf-home -e XDG_CONFIG_HOME=/cf-home/.config `
  healthflow-api:latest cf auth login --no-browser --no-use-keyring

# 5. Dry-run & Deploy lên Cloudflare
docker run --rm -it `
  -v healthflow-cf-auth:/cf-home -e HOME=/cf-home -e XDG_CONFIG_HOME=/cf-home/.config `
  healthflow-api:latest cf deploy --dry-run

docker run --rm -it `
  -v healthflow-cf-auth:/cf-home -e HOME=/cf-home -e XDG_CONFIG_HOME=/cf-home/.config `
  healthflow-api:latest cf deploy
```

---

## 9. Triển khai kèm `firestore.rules` (hoàn thiện bảo mật backend)

Nếu bạn cũng triển khai dự án Firebase riêng đi kèm Worker này, deploy file `firestore.rules` ở thư mục gốc repo bằng Firebase CLI:

```bash
firebase deploy --only firestore:rules
```

Chạy bộ test bảo mật cho rules (chi tiết trong `tests/firestore-rules/README.md`):

```bash
cd tests/firestore-rules
npm install
npm test
```

---

## 10. Khắc phục sự cố thường gặp (Troubleshooting)

| Triệu chứng / Mã lỗi | Nguyên nhân phổ biến | Cách xử lý |
|---|---|---|
| `503 service_unconfigured` ở `/api/v1/gemini/generate` | Thiếu `GEMINI_API_KEY` hoặc chưa điền `FIREBASE_PROJECT_ID` trong `cloudflare.config.ts` / `.dev.vars` | Điền `FIREBASE_PROJECT_ID`, chạy lại `cf deploy`, và kiểm tra lại cả 2 secrets trên Cloudflare |
| `503 service_unconfigured` ở `/api/v1/usda/foods/search` | Thiếu `USDA_API_KEY` (hoặc bị ghi đè khi dùng `cf workers secrets update` bản beta) | Kiểm tra mục **Variables and Secrets** trên Dashboard hoặc cập nhật lại cả 2 secret |
| `401 auth_invalid` / `Invalid audience` | `FIREBASE_PROJECT_ID` của Worker khác với project Firebase mà app Flutter đang đăng nhập | Đối chiếu `FIREBASE_PROJECT_ID` với `projectId` trong `lib/firebase_options.dart` / `google-services.json` |
| `401 auth_missing` trên app Flutter | Người dùng chưa đăng nhập Firebase Auth (mới dùng tài khoản local SQLite hoặc bỏ qua đăng nhập) | Đăng nhập bằng tài khoản Firebase/Google trong app; trước khi đăng nhập, AI sẽ dùng chế độ offline |
| Lỗi CORS khi chạy Flutter Web | Origin trình duyệt chưa có trong `ALLOWED_ORIGINS` | Thêm origin (vd `https://user.github.io`) vào `ALLOWED_ORIGINS` trong `cloudflare.config.ts` và deploy lại |
| `429 rate_limited` | Vượt quá ngưỡng mỗi phút (`RATE_LIMIT_GEMINI_PER_MIN=15`, `RATE_LIMIT_USDA_PER_MIN=30`) | Chờ theo header `Retry-After`. Lưu ý `IsolateRateLimiter` chỉ tính theo từng isolate; để giới hạn toàn cục trên production cần bật **Cloudflare WAF Rate Limiting Rules** (có thể yêu cầu gói trả phí tùy tài khoản) |
| `cf dev` mở cổng `8787` nhưng app debug gọi `8788` | `ApiConfig.usdaBaseUrl` mặc định trỏ `127.0.0.1:8788` (cổng của `backend/usda.mjs`) khi không truyền URL | Hoặc chạy `cf dev --port 8788`, hoặc truyền rõ `--dart-define=HEALTHFLOW_API_BASE_URL=http://127.0.0.1:8787` |
