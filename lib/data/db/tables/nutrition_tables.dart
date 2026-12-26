import 'package:sqflite/sqflite.dart';

/// Bảng dành cho module Dinh dưỡng & Nước uống (thành viên phụ trách Dinh dưỡng).
///
/// Khớp với `FoodItem.toMap()`, `MealEntry.toMap()`, `MealCombo` trong
/// `lib/models/nutrition.dart` và `lib/models/meal_combo.dart`.
class NutritionTables {
  NutritionTables._();

  static const String tableFoodItems = 'food_items';
  static const String tableMealEntries = 'meal_entries';
  static const String tableMealCombos = 'meal_combos';
  static const String tableWaterLogs = 'water_logs';

  /// Cài đặt phụ của module (yêu thích, công thức, mục tiêu, cốc nước...).
  static const String tableKv = 'nutrition_kv';

  /// Hàng đợi tombstone lưu vết các bản ghi dinh dưỡng đã xóa khi offline
  /// để tự động xóa bù trên Cloud Firestore khi có mạng lại.
  static const String tableDeletions = 'nutrition_deletions';

  static Future<void> ensureSchema(Database db) => create(db);

  /// Nâng cấp idempotent lên schema v5: thêm cột `user_id` vào `food_items`
  /// (món seed dùng chung giữ `user_id = ''`, món tự tạo lưu đúng `user_id`)
  /// và bổ sung các index cô lập theo người dùng.
  static Future<void> migrateToV5(Database db) async {
    final info = await db.rawQuery('PRAGMA table_info($tableFoodItems)');
    if (info.isEmpty) return;
    final columns = {for (final row in info) row['name'] as String};
    if (!columns.contains('user_id')) {
      await db.execute(
        "ALTER TABLE $tableFoodItems ADD COLUMN user_id TEXT NOT NULL DEFAULT ''",
      );
    }

    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_food_items_user
      ON $tableFoodItems (user_id)
    ''');

    final comboInfo = await db.rawQuery('PRAGMA table_info($tableMealCombos)');
    if (comboInfo.isNotEmpty) {
      await db.execute('''
        CREATE INDEX IF NOT EXISTS idx_meal_combos_user
        ON $tableMealCombos (user_id)
      ''');
    }
  }

  static Future<void> create(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tableFoodItems (
        id TEXT PRIMARY KEY,
        user_id TEXT NOT NULL DEFAULT '',
        name TEXT NOT NULL,
        category TEXT NOT NULL,
        calories INTEGER NOT NULL,
        protein REAL NOT NULL,
        carbs REAL NOT NULL,
        fat REAL NOT NULL,
        serving_label TEXT NOT NULL DEFAULT '1 phần',
        sugar REAL NOT NULL DEFAULT 0,
        sodium REAL NOT NULL DEFAULT 0,
        fiber REAL NOT NULL DEFAULT 0,
        updated_at INTEGER NOT NULL,
        synced INTEGER NOT NULL DEFAULT 0
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tableMealEntries (
        id TEXT PRIMARY KEY,
        user_id TEXT NOT NULL,
        food_id TEXT NOT NULL,
        food_name TEXT NOT NULL,
        slot TEXT NOT NULL,
        portion REAL NOT NULL,
        calories INTEGER NOT NULL,
        protein REAL NOT NULL,
        carbs REAL NOT NULL,
        fat REAL NOT NULL,
        eaten_at INTEGER NOT NULL,
        water_ml INTEGER NOT NULL DEFAULT 0,
        sugar REAL NOT NULL DEFAULT 0,
        sodium REAL NOT NULL DEFAULT 0,
        fiber REAL NOT NULL DEFAULT 0,
        note TEXT,
        photo_path TEXT,
        updated_at INTEGER NOT NULL,
        synced INTEGER NOT NULL DEFAULT 0
      )
    ''');

    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_meal_entries_user_time
      ON $tableMealEntries (user_id, eaten_at DESC)
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tableMealCombos (
        id TEXT PRIMARY KEY,
        user_id TEXT NOT NULL,
        name TEXT NOT NULL,
        items_json TEXT NOT NULL,
        updated_at INTEGER NOT NULL,
        synced INTEGER NOT NULL DEFAULT 0
      )
    ''');

    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_meal_combos_user
      ON $tableMealCombos (user_id)
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tableWaterLogs (
        user_id TEXT NOT NULL,
        day_key TEXT NOT NULL,
        ml INTEGER NOT NULL DEFAULT 0,
        updated_at INTEGER NOT NULL,
        synced INTEGER NOT NULL DEFAULT 0,
        PRIMARY KEY (user_id, day_key)
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tableKv (
        k TEXT PRIMARY KEY,
        v TEXT NOT NULL,
        updated_at INTEGER NOT NULL,
        synced INTEGER NOT NULL DEFAULT 0
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tableDeletions (
        id TEXT PRIMARY KEY,
        user_id TEXT NOT NULL,
        col TEXT NOT NULL,
        deleted_at INTEGER NOT NULL
      )
    ''');

    await migrateToV5(db);
  }
}
