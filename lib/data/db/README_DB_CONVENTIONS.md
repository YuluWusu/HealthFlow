# Hướng dẫn dùng SQLite & SyncService dùng chung (dành cho các thành viên)

Nền tảng SQLite và Firebase đã được nhóm trưởng dựng sẵn. Mỗi thành viên chỉ cần làm phần `Sqflite...Store` cho module của mình theo đúng quy ước dưới đây để tránh conflict khi merge.

## 1. File bảng của từng người
Không sửa file của người khác, chỉ chỉnh đúng file bảng của mình nếu cần thêm cột:
- **Nhóm trưởng**: `lib/data/db/tables/core_tables.dart` (`users`, `app_settings`, `sync_logs`)
- **TV Sức khỏe**: `lib/data/db/tables/health_tables.dart` (`health_metrics`)
- **TV Tập luyện**: `lib/data/db/tables/workout_tables.dart` (`workouts`, `workout_logs`)
- **TV Dinh dưỡng**: `lib/data/db/tables/nutrition_tables.dart` (`food_items`, `meal_entries`, `meal_combos`, `water_logs`)

## 2. Quy ước cột chuẩn
- `id TEXT PRIMARY KEY`
- Bảng dữ liệu cá nhân đều có `user_id TEXT NOT NULL` (= `User.id` / Firebase `uid`)
- Thời gian lưu `INTEGER` (`DateTime.millisecondsSinceEpoch`), `bool` lưu `0` hoặc `1`
- Hai cột đồng bộ: `updated_at INTEGER NOT NULL`, `synced INTEGER NOT NULL DEFAULT 0`
- Dùng helper `withSyncMeta(model.toMap())` trong `db_conventions.dart` khi `insert`/`update`.

## 3. Cách mở DB trong Store của bạn
```dart
class SqfliteHealthStore implements HealthStore {
  SqfliteHealthStore(this._db);
  final Database _db;
  // hoặc lấy trực tiếp qua AppDatabase.instance.database
}
```
Khi xong, truyền store vào `AppData(...)` trong `lib/main.dart`.

## 4. Đồng bộ với Cloud Firestore
Dùng `SyncService.instance` trong `lib/services/sync_service.dart` (không cần tự viết code Firestore):
- Đẩy 1 bản ghi: `await SyncService.instance.pushRecord(userId: uid, collection: 'health_metrics', docId: item.id, data: item.toMap());`
- Kéo toàn bộ collection khi đăng nhập máy mới: `final rows = await SyncService.instance.pullCollection(userId: uid, collection: 'health_metrics');`
