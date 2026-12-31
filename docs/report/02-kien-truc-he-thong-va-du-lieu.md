# 02 — Kiến trúc Hệ thống và Dữ liệu (SQLite v5)

## 1. Kiến trúc Offline-first phân lớp

Mọi thao tác đọc/ghi dữ liệu của người dùng đi xuống **SQLite cục bộ (`healthflow.db`)** trước để bảo đảm phản hồi ngay khi mất mạng. Khi có tài khoản Firebase đã đăng nhập và kết nối Internet, `SyncService` đồng bộ dữ liệu lên Cloud Firestore; các lời gọi AI Gemini và tìm kiếm USDA được định tuyến qua **Cloudflare Worker Proxy**.

```mermaid
flowchart TD
  UI["Flutter UI Layer (51 screens, 12 design_system files)"] --> SVC["Services & Engines (28 services)"]
  SVC --> REPO["Repositories (Health, Nutrition, Workout, Auth)"]
  REPO --> SQL["SQLite Offline-First (healthflow.db v5)"]
  SVC --> AI["On-device AI (TFLite + ML Kit)"]
  REPO -. "Khi đăng nhập" .-> SYNC["SyncService (theo fbUser.uid)"]
  SYNC -. "HTTPS + firestore.rules" .-> FS["Cloud Firestore"]
  SVC -. "Bearer Firebase ID Token" .-> WORKER["Cloudflare Worker Proxy (ssiic-2026)"]
  WORKER --> GEMINI["Google Gemini API"]
  WORKER --> USDA["USDA FoodData Central API"]
```

## 2. Quy mô cấu trúc mã nguồn (`lib/`)

| Thư mục | Số tệp Dart | Vai trò chính |
|---|---:|---|
| `lib/screens/` | `51` | Màn hình chính, phân hệ Sức khỏe, Tập luyện, Dinh dưỡng, Cài đặt, Tour |
| `lib/services/` | `28` | `ApiConfig`, `SyncService`, `RemoteCoachService`, `HealthCoachEngine`, `HealthRagService`, `VietnameseFoodClassifier`, `SmartHealthCadenceService`, `WorkoutReminderService` |
| `lib/design_system/` | `12` | Emerald Glassmorphism components, theme tokens, charts (`hf_charts.dart`, `hf_backdrop.dart`) |
| `lib/data/` | — | `AppDatabase`, SQLite stores, repositories, USDA/Open Food Facts services, Calisthenics catalog |
| `lib/features/` | — | `pose_vision` (ML Kit Pose, `PoseAnalyzer`, `TfliteFrontLeverEvaluator`, `PoseVoiceCoach`), `meal_planner` |
| `lib/utils/`, `lib/models/`, `lib/widgets/`, `lib/theme/` | — | Thuật toán `PpgAnalyzer`, `HealthRuleEngine`, model dữ liệu, dashboard widgets |

## 3. Cơ sở dữ liệu SQLite `healthflow.db` phiên bản `v5`

Theo [db_conventions.dart](../../lib/data/db/db_conventions.dart) và [app_database.dart](../../lib/data/db/app_database.dart), cơ sở dữ liệu dùng hằng `kDbVersion = 5` và tách thành 4 tệp bảng độc lập dưới `lib/data/db/tables/`:

| Tệp định nghĩa | Nhóm bảng | Ghi chú đồng bộ |
|---|---|---|
| `core_tables.dart` | `users`, `app_settings`, `sync_logs` | Metadata cốt lõi và nhật ký đồng bộ |
| `health_tables.dart` | `health_metrics` | Chỉ số sức khỏe kèm index `idx_health_metrics_user_type_time` |
| `workout_tables.dart` | `workouts`, `workout_logs`, `custom_workout_plans`, `workout_kv`, `workout_deletions` | Lưu tập luyện và tombstone xóa |
| `nutrition_tables.dart` | `food_items`, `meal_entries`, `meal_combos`, `water_logs` | Cô lập `user_id` ở `v5`; `seed` món ăn mặc định dùng `user_id = ''` |

### 3.1. Di trú schema `v4 → v5` và cô lập đa người dùng (`6b1fde7`)

- `AppDatabase.upgradeTables()` gọi `NutritionTables.migrateToV5(db)` khi `oldVersion < 5`: thêm cột `user_id` vào `food_items` (idempotent qua `PRAGMA table_info`, giữ nguyên dữ liệu seed với `user_id = ''`), tạo index đa người dùng (`idx_food_items_user`, `idx_meal_combos_user`, `idx_health_metrics_user_type_time`).
- Cô lập toàn bộ thao tác `syncPending`, `UPDATE`, `DELETE` theo `user_id` trên các SQLite store; bọc `db.transaction` khi xóa kèm tombstone trong `SqfliteNutritionStore`.
- Hỗ trợ xóa sạch dữ liệu theo tài khoản qua `AppDatabase.purgeUserData(db, userId)` (giữ nguyên dữ liệu seed `user_id = ''`) kết hợp `SyncService.purgeCloudUserData(uid)` và `_clearUserPrefs(userId)`.
- Cô lập các khóa `SharedPreferences` theo `userId` (có fallback đọc khóa cũ 1 lần): `smart_cadence_*`, `health_ring_tracked_types_v1`, `pose_voice_coach_enabled_v1`, `hf_barcode_products_v1`.

### 3.2. Nhất quán dữ liệu xuyên phân hệ (Batch 3)

- Truyền `prefs` vào `StepTracker(prefs: prefs)` để giữ bền dữ liệu bước chân qua các lần khởi động lại.
- Tách `todaySummary` / `todayWaterMl` khỏi `_selectedDay` trong `NutritionRepository` để `HomeScreen` và `CrossModuleIntelligenceEngine` luôn đọc đúng số liệu ngày hôm nay.
- Bổ sung tham số `syncToHealthStore` trong `AuthRepository.updateProfile` để chặn nhân đôi bản ghi cân nặng khi cập nhật từ `HealthScreen`.
- `SyncService.syncAllForUser` gọi cả `nutrition.syncPending(user.id)` và `SyncedHealthStore` giữ nguyên trường `source`.

## 4. Quy ước đồng bộ Firestore

Mỗi dòng cục bộ gắn metadata `updated_at` (epoch ms) và `synced` (`0`/`1`) qua `withSyncMeta(...)`. Trước khi đẩy lên Firestore, `stripSyncMeta(...)` loại bỏ cột nội bộ `synced`. Đường dẫn trên Firestore luôn đi theo `users/{fbUser.uid}/...` và chịu kiểm soát của [firestore.rules](../../firestore.rules) (chi tiết tại [03-kien-truc-bao-mat.md](./03-kien-truc-bao-mat.md)).
