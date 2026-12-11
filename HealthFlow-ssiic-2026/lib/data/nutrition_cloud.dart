import '../services/sync_service.dart';

/// Cổng tới đám mây cho module Dinh dưỡng: `users/{userId}/{col}/{id}`.
abstract class NutritionCloud {
  static const cols = [
    'food_items',
    'meal_entries',
    'meal_combos',
    'water_logs',
    'nutrition_kv',
  ];

  Future<void> put(String userId, String col, String id, Map<String, Object?> data);

  Future<void> remove(String userId, String col, String id);

  /// Toàn bộ tài liệu của người dùng: `col` → `id` → dữ liệu.
  Future<Map<String, Map<String, Map<String, Object?>>>> pull(String userId);
}

/// Dùng [SyncService] của nhóm (Firebase Auth + Firestore). Chưa đăng nhập Firebase
/// hoặc mất mạng thì các hàm này không làm gì, dữ liệu vẫn nằm an toàn trong SQLite.
class SyncNutritionCloud implements NutritionCloud {
  SyncNutritionCloud([SyncService? sync]) : _sync = sync ?? SyncService.instance;

  final SyncService _sync;

  @override
  Future<void> put(String userId, String col, String id, Map<String, Object?> data) =>
      _sync.pushRecord(userId: userId, collection: col, docId: id, data: data);

  @override
  Future<void> remove(String userId, String col, String id) =>
      _sync.deleteRecord(userId: userId, collection: col, docId: id);

  @override
  Future<Map<String, Map<String, Map<String, Object?>>>> pull(String userId) async => {
        for (final col in NutritionCloud.cols)
          col: {
            for (final r in await _sync.pullCollection(userId: userId, collection: col))
              r['id'] as String: r,
          },
      };
}
