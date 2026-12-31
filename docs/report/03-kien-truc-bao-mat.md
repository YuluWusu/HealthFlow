# 03 — Kiến trúc Bảo mật, AI Safety và Phát hành Android

Hệ thống áp dụng phòng thủ theo chiều sâu gồm 4 lớp: **(1) Cloudflare Worker Proxy**, **(2) Cloud Firestore Security Rules**, **(3) Bảo mật Client & Vòng đời xác thực**, và **(4) AI Safety & Gia cố bản build Release Android**.

## 1. Luồng gọi API qua Cloudflare Worker Proxy

Ứng dụng bản Release **không** giữ `GEMINI_API_KEY` hay `USDA_API_KEY`. Toàn bộ yêu cầu đi qua Worker `ssiic-2026` ([workers/healthflow-api/](../../workers/healthflow-api/README.md)):

```mermaid
sequenceDiagram
  participant App as "Flutter App (ApiConfig + RemoteCoachService)"
  participant FB as "Firebase Auth"
  participant W as "Cloudflare Worker (ssiic-2026)"
  participant JWKS as "Google JWKS"
  participant G as "Google Gemini API"

  App->>FB: "currentUser.getIdToken()"
  FB-->>App: "Firebase ID Token (RS256 JWT)"
  App->>W: "POST /api/v1/gemini/generate (Authorization: Bearer token)"
  W->>JWKS: "Xác thực chữ ký RS256, iss, aud, exp, iat, sub"
  W->>W: "Kiểm tra email_verified (403 nếu chưa xác minh)"
  W->>W: "Giới hạn 64 KiB + IsolateRateLimiter (15/phút)"
  W->>W: "Cô lập dataSummary trong <user_health_context>"
  W->>G: "Gắn GEMINI_API_KEY từ secret (timeout 10s/model, fallback 3 model)"
  G-->>W: "Phản hồi Gemini"
  W-->>App: "JSON chuẩn hóa { text, model, finishReason }"
```

### 1.1. Cấu hình và endpoint của `workers/healthflow-api/`

- **Cấu hình không chứa secret ([cloudflare.config.ts](../../workers/healthflow-api/cloudflare.config.ts)):** tên Worker `ssiic-2026`, `compatibilityDate: "2026-12-08"`, `FIREBASE_PROJECT_ID = "healthflow-39393"` (đã sửa từ `"ssiic-2026"` ở Batch 4 / `6b1fde7`), `GEMINI_DEFAULT_MODEL = "gemini-3-flash-preview"`, `RATE_LIMIT_GEMINI_PER_MIN = "15"`, `RATE_LIMIT_USDA_PER_MIN = "30"`. Hai secret `GEMINI_API_KEY` và `USDA_API_KEY` chỉ lưu trên Cloudflare Secrets.
- **Các endpoint được phép (không có generic proxy, route lạ trả `404`):**

| Method | Path | Xác thực | Cơ chế bảo vệ & hành vi |
|---|---|---|---|
| `GET` | `/health` | Public | Kiểm tra sống `{ "status": "ok" }` |
| `POST` | `/api/v1/gemini/generate` | Firebase ID Token (`Bearer`) | RS256 JWKS (`iss`/`aud`/`exp`/`iat`/`sub`), chặn `!user.emailVerified` (`403 email_not_verified`), giới hạn `64 KiB`, tách `contents` theo vai trò `user`/`model`, cô lập `dataSummary` trong `<user_health_context>`, timeout `10s`/model, fallback `gemini-3-flash-preview` → `gemini-3.1-flash-lite-preview` → `gemini-2.5-flash` |
| `GET` | `/api/v1/usda/foods/search` | Public (validate + cache + burst-limit) | Validate `query` (`2..120`), `pageSize` (`1..60`), cache `6h` qua Workers Cache API, rate limit `30`/phút, telemetry `X-Request-Id` và `X-Nginx-Intercept`, đính `USDA_API_KEY` phía server |

- **Proxy cục bộ (`backend/usda.mjs`):** đã cập nhật ở Batch 4 để chuyển tiếp `x-forwarded-for`, `x-request-id` và các biến `GEMINI_DEFAULT_MODEL`, `RATE_LIMIT_*`.
- **Triển khai & hướng dẫn tái lập:** container `node:22-slim` kèm wizard [`deploy-worker.bat`](../../workers/healthflow-api/deploy-worker.bat) (ưu tiên Docker, fallback Podman) và hướng dẫn từng bước bằng `cf` CLI tại [docs/cloudflare-worker-setup-guide.md](../cloudflare-worker-setup-guide.md).
- **Giới hạn đã ghi nhận:** `IsolateRateLimiter` hoạt động trong bộ nhớ từng Worker isolate nên **không đồng nhất toàn cục** giữa các Cloudflare PoP; nếu cần chặn toàn cục quy mô lớn cần bật **Cloudflare WAF Rate Limiting Rules** hoặc Durable Object.

## 2. Cloud Firestore Security Rules (`firestore.rules`)

File [firestore.rules](../../firestore.rules) (`rules_version = '2'`) áp dụng nguyên tắc **owner-only** (`isOwner(uid)` kiểm tra `request.auth != null && request.auth.uid == uid`) và **default-deny**:

- **11 đường dẫn được phép:** `users/{uid}`, `health_metrics`, `workout_logs`, `custom_workout_plans`, `workout_kv`, `food_items`, `meal_entries`, `meal_combos`, `water_logs`, `nutrition_kv`, và `meta/settings`. Mọi collection/path khác (gồm truy vấn cũ `users.where('email')` không xác thực và `support_feedback` trực tiếp) đều bị từ chối ở `match /{document=**} { allow read, write: if false; }`.
- **Chặn 10 trường auth/secret cấm** (`hasNoForbiddenAuthFields`): `password_hash`, `password`, `raw_password`, `api_key`, `gemini_api_key`, `usda_api_key`, `client_secret`, `refresh_token`, `access_token`, `id_token`.
- **Ràng buộc schema & kích thước:**
  - `users/{uid}`: tối đa `30` keys, kiểm tra kiểu dữ liệu và biên số học (`height_cm` `0..350`, `weight_kg` `0..700`, `age` `0..150`, `daily_calorie_goal` `0..20000`).
  - Bản ghi nghiệp vụ (`isValidOwnedRecord`): tối đa `60` keys, `updated_at` kiểu `number` nếu có.
  - KV (`isValidKvRecord`): tối đa `10` keys.
  - `meta/settings`: chỉ cho phép `['values', 'updated_at']`, `values.size() <= 100`.
- **Kiểm thử quy tắc:** `7` test emulator tại [firestore.rules.test.mjs](../../tests/firestore-rules/firestore.rules.test.mjs).

## 3. Bảo mật Client & AI Safety (Batch 2 & Batch 4 — `6b1fde7`)

| Hạng mục | Biện pháp đã triển khai | Tệp nguồn |
|---|---|---|
| **Khóa API key ở Release** | `ApiConfig.geminiApiKey` và `usdaApiKey` chỉ đọc trong `kDebugMode`; bản Release bắt buộc đi qua `HEALTHFLOW_API_BASE_URL` (chỉ nhận `https://`). `debugPrint` bọc trong `kDebugMode` và chỉ log `runtimeType`. | [api_config.dart](../../lib/services/api_config.dart) |
| **Chặn Auth bypass & OTP cục bộ** | `isDemoAuthAllowed = kDebugMode || ENABLE_DEMO_MODE`, chặn chiếm tài khoản Firebase/mật khẩu đã tồn tại; gỡ reset mật khẩu cục bộ không xác thực và OTP offline từ timestamp; `changePassword` trả lỗi rõ `FirebaseAuthException`. | `lib/data/auth_repository.dart` |
| **Xác thực định danh khi đồng bộ** | `SyncService` dùng `fbUser.uid` thay cho `userId` truyền vào; hỗ trợ `purgeCloudUserData(uid)` khi xóa tài khoản. | `lib/services/sync_service.dart` |
| **Chống Prompt Injection** | Worker tách `contents` theo vai trò `user`/`model` và bọc dữ liệu người dùng + trích dẫn trong `<user_health_context>` ở `systemInstruction` với chỉ thị cấm thực thi lệnh bên trong. | [gemini.ts](../../workers/healthflow-api/src/routes/gemini.ts) |
| **Cổng an toàn y tế cục bộ** | Trong `HealthCoachEngine`, cổng sinh hiệu nguy cấp chạy **trước và độc lập** với từ khóa; chỉ gửi tối đa `3` đoạn RAG ngắn (`<= 1.500` ký tự) lên Cloud và chỉ gắn `sources` thực sự gửi đi; `CloudLlmEnhancer.timeout` đặt `22s`. | [health_coach_engine.dart](../../lib/services/health_coach_engine.dart) |

## 4. Gia cố Android Release Build

- [AndroidManifest.xml](../../android/app/src/main/AndroidManifest.xml): đặt `android:allowBackup="false"` và `android:usesCleartextTraffic="false"` (chặn sao lưu dữ liệu sức khỏe không kiểm soát và chặn HTTP rõ).
- **Ký phát hành & giữ lớp:** cấu hình đọc khóa ký từ `android/key.properties` (chưa có thì fallback debug), bổ sung `android/app/proguard-rules.pro` (Flutter, `flutter_local_notifications`, Gson, `sqflite`, `audioplayers`, `pedometer`, Firebase, ML Kit, TFLite) và `android/app/src/main/res/raw/keep.xml`.
- **Lưu ý minh bạch:** R8 (`isMinifyEnabled` / `isShrinkResources`) đang tạm tắt cho bản pilot sau khi phát hiện crash trên thiết bị thật ở đợt thử nghiệm trước; cần kiểm thử lại kỹ khi bật lại R8 cho bản production.
- **Lưu ý khóa cũ trong lịch sử Git:** khóa USDA cũ từng xuất hiện ở các commit trước khi chuyển sang Worker proxy — cần thu hồi/xoay vòng phía nhà cung cấp.
