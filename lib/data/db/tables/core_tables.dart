import 'package:sqflite/sqflite.dart';

/// Bảng lõi do Nhóm trưởng quản lý:
/// - `users`: hồ sơ tài khoản, chiều cao, cân nặng, mục tiêu, trạng thái onboarding
/// - `app_settings`: cài đặt ứng dụng (âm thanh, thông báo, nhắc bữa ăn...)
/// - `sync_logs`: nhật ký sao lưu / khôi phục dữ liệu SQLite <-> Firebase
class CoreTables {
  CoreTables._();

  static const String tableUsers = 'users';
  static const String tableAppSettings = 'app_settings';
  static const String tableSyncLogs = 'sync_logs';

  static Future<void> create(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tableUsers (
        id TEXT PRIMARY KEY,
        full_name TEXT NOT NULL,
        email TEXT NOT NULL UNIQUE,
        password_hash TEXT NOT NULL,
        height_cm REAL NOT NULL DEFAULT 165,
        weight_kg REAL NOT NULL DEFAULT 55,
        daily_calorie_goal INTEGER NOT NULL DEFAULT 2000,
        health_goal TEXT NOT NULL DEFAULT 'Giữ dáng',
        gender TEXT NOT NULL DEFAULT 'male',
        target_weight_kg REAL,
        avatar_path TEXT,
        onboarding_done INTEGER NOT NULL DEFAULT 0,
        auth_provider TEXT NOT NULL DEFAULT 'password',
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL,
        synced INTEGER NOT NULL DEFAULT 0
      )
    ''');

    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_users_email
      ON $tableUsers (email)
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tableAppSettings (
        user_id TEXT NOT NULL,
        setting_key TEXT NOT NULL,
        setting_value TEXT NOT NULL,
        updated_at INTEGER NOT NULL,
        synced INTEGER NOT NULL DEFAULT 0,
        PRIMARY KEY (user_id, setting_key)
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tableSyncLogs (
        id TEXT PRIMARY KEY,
        user_id TEXT NOT NULL,
        action TEXT NOT NULL,
        status TEXT NOT NULL,
        item_count INTEGER NOT NULL DEFAULT 0,
        message TEXT,
        created_at INTEGER NOT NULL
      )
    ''');

    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_sync_logs_user_time
      ON $tableSyncLogs (user_id, created_at DESC)
    ''');
  }
}
