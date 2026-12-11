import 'package:sqflite/sqflite.dart';

/// Bảng lõi do Nhóm trưởng quản lý:
/// - `users`: hồ sơ tài khoản, tên hiển thị, ngày sinh, chiều cao, cân nặng, vận động, avatar, onboarding
/// - `app_settings`: cài đặt ứng dụng (âm thanh, thông báo, theme, bước chân, quyền...)
/// - `sync_logs`: nhật ký sao lưu / khôi phục dữ liệu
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
        display_name TEXT NOT NULL DEFAULT '',
        email TEXT NOT NULL UNIQUE,
        password_hash TEXT NOT NULL,
        height_cm REAL NOT NULL DEFAULT 165,
        weight_kg REAL NOT NULL DEFAULT 55,
        age INTEGER NOT NULL DEFAULT 25,
        birth_date INTEGER,
        activity_level TEXT NOT NULL DEFAULT 'light',
        daily_calorie_goal INTEGER NOT NULL DEFAULT 2000,
        health_goal TEXT NOT NULL DEFAULT 'Giữ dáng',
        gender TEXT NOT NULL DEFAULT 'male',
        target_weight_kg REAL,
        avatar_path TEXT,
        avatar_base64 TEXT,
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

  /// Bổ sung các cột mới cho DB đã tạo từ phiên bản trước mà không làm mất dữ liệu.
  static Future<void> ensureSchema(Database db) async {
    await create(db);
    final info = await db.rawQuery('PRAGMA table_info($tableUsers)');
    final columns = {for (final row in info) row['name'] as String};

    Future<void> addColumn(String name, String ddl) async {
      if (columns.contains(name)) return;
      await db.execute('ALTER TABLE $tableUsers ADD COLUMN $name $ddl');
    }

    await addColumn('display_name', "TEXT NOT NULL DEFAULT ''");
    await addColumn('age', 'INTEGER NOT NULL DEFAULT 25');
    await addColumn('birth_date', 'INTEGER');
    await addColumn('activity_level', "TEXT NOT NULL DEFAULT 'light'");
    await addColumn('avatar_base64', 'TEXT');
    await addColumn('onboarding_done', 'INTEGER NOT NULL DEFAULT 0');
    await addColumn('auth_provider', "TEXT NOT NULL DEFAULT 'password'");

    // Đồng bộ tên hiển thị cho các tài khoản cũ chưa có display_name.
    await db.execute(
      "UPDATE $tableUsers SET display_name = full_name WHERE display_name = ''",
    );
  }
}
