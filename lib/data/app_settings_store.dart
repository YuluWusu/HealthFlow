import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';

import 'db/app_database.dart';
import 'db/db_conventions.dart';
import 'db/tables/core_tables.dart';

/// Lưu trữ cài đặt ứng dụng tập trung vào bảng SQLite `app_settings`.
///
/// Thay thế việc ghi rải rác trong `SharedPreferences`. Nếu database chưa mở
/// (ví dụ trong môi trường unit test), tự động dự phòng bằng `SharedPreferences`
/// để không làm gián đoạn ứng dụng.
class AppSettingsStore {
  AppSettingsStore({Database? database}) : _overrideDb = database;

  static final AppSettingsStore instance = AppSettingsStore();

  static const String globalUserId = 'global';
  static const String keySoundEnabled = 'sound_enabled';
  static const String keyNotificationsEnabled = 'notifications_enabled';

  final Database? _overrideDb;

  Future<Database?> _resolveDb() async {
    if (_overrideDb != null && _overrideDb.isOpen) return _overrideDb;
    if (AppDatabase.instance.isOpen) return AppDatabase.instance.database;
    return null;
  }

  Future<String?> getString(
    String key, {
    String userId = globalUserId,
  }) async {
    final db = await _resolveDb();
    if (db != null) {
      final rows = await db.query(
        CoreTables.tableAppSettings,
        columns: ['setting_value'],
        where: 'user_id = ? AND setting_key = ?',
        whereArgs: [userId, key],
        limit: 1,
      );
      if (rows.isNotEmpty) {
        return rows.first['setting_value'] as String?;
      }
    }

    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString('${userId}_$key') ?? prefs.getString(key);
    } catch (_) {
      return null;
    }
  }

  Future<void> setString(
    String key,
    String value, {
    String userId = globalUserId,
    bool synced = false,
  }) async {
    final db = await _resolveDb();
    if (db != null) {
      await db.insert(
        CoreTables.tableAppSettings,
        {
          'user_id': userId,
          'setting_key': key,
          'setting_value': value,
          kColUpdatedAt: nowEpochMs(),
          kColSynced: synced ? 1 : 0,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('${userId}_$key', value);
    } catch (_) {}
  }

  Future<bool?> getBool(
    String key, {
    String userId = globalUserId,
  }) async {
    final raw = await getString(key, userId: userId);
    if (raw == null) {
      try {
        final prefs = await SharedPreferences.getInstance();
        return prefs.getBool(key);
      } catch (_) {
        return null;
      }
    }
    if (raw == '1' || raw == 'true') return true;
    if (raw == '0' || raw == 'false') return false;
    return null;
  }

  Future<void> setBool(
    String key,
    bool value, {
    String userId = globalUserId,
  }) async {
    await setString(key, value ? '1' : '0', userId: userId);
  }

  /// Lấy toàn bộ cặp key-value của một người dùng (gồm cả cài đặt global)
  /// để đồng bộ lên Cloud Firestore.
  Future<Map<String, String>> getAllForUser(String userId) async {
    final db = await _resolveDb();
    if (db == null) return const {};

    final rows = await db.query(
      CoreTables.tableAppSettings,
      where: 'user_id = ? OR user_id = ?',
      whereArgs: [userId, globalUserId],
    );
    return {
      for (final row in rows)
        row['setting_key'] as String: row['setting_value'] as String,
    };
  }

  /// Ghi đè nhiều cài đặt từ Cloud Firestore xuống SQLite.
  Future<void> applyMap(
    Map<String, String> settings, {
    String userId = globalUserId,
  }) async {
    for (final entry in settings.entries) {
      await setString(
        entry.key,
        entry.value,
        userId: userId,
        synced: true,
      );
    }
  }

  /// Đánh dấu toàn bộ cài đặt của người dùng đã đồng bộ.
  Future<void> markAllSynced(String userId) async {
    final db = await _resolveDb();
    if (db == null) return;
    await db.update(
      CoreTables.tableAppSettings,
      {kColSynced: 1},
      where: 'user_id = ? OR user_id = ?',
      whereArgs: [userId, globalUserId],
    );
  }
}
