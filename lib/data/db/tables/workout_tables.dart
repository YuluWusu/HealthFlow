import 'package:sqflite/sqflite.dart';

/// Bảng dành cho module Tập luyện (thành viên phụ trách Tập luyện).
///
/// Khớp với `Workout.toMap()`, `WorkoutLog.toMap()` và `CustomWorkoutPlan.toMap()`
/// trong `lib/models/workout.dart`, kèm `updated_at` và `synced` để đồng bộ
/// hai chiều với Cloud Firestore.
class WorkoutTables {
  WorkoutTables._();

  static const String tableWorkouts = 'workouts';
  static const String tableWorkoutLogs = 'workout_logs';
  static const String tableCustomPlans = 'custom_workout_plans';
  static const String tableWorkoutDeletions = 'workout_deletions';
  static const String tableWorkoutKv = 'workout_kv';

  static Future<void> create(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tableWorkouts (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        duration_minutes INTEGER NOT NULL,
        calories_burned INTEGER NOT NULL,
        intensity TEXT NOT NULL,
        category TEXT NOT NULL DEFAULT 'Khác',
        updated_at INTEGER NOT NULL,
        synced INTEGER NOT NULL DEFAULT 0
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tableWorkoutLogs (
        id TEXT PRIMARY KEY,
        user_id TEXT NOT NULL,
        workout_id TEXT NOT NULL,
        workout_name TEXT NOT NULL,
        minutes INTEGER NOT NULL,
        calories_burned INTEGER NOT NULL,
        completed_at INTEGER NOT NULL,
        duration_seconds INTEGER NOT NULL DEFAULT 0,
        category TEXT NOT NULL DEFAULT 'Khác',
        intensity TEXT NOT NULL DEFAULT 'moderate',
        exercises_completed INTEGER NOT NULL DEFAULT 0,
        feedback TEXT NOT NULL DEFAULT '',
        note TEXT NOT NULL DEFAULT '',
        updated_at INTEGER NOT NULL,
        synced INTEGER NOT NULL DEFAULT 0
      )
    ''');

    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_workout_logs_user_time
      ON $tableWorkoutLogs (user_id, completed_at DESC)
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tableCustomPlans (
        id TEXT PRIMARY KEY,
        user_id TEXT NOT NULL,
        name TEXT NOT NULL,
        description TEXT NOT NULL DEFAULT '',
        category TEXT NOT NULL DEFAULT 'Tùy chỉnh',
        intensity TEXT NOT NULL DEFAULT 'moderate',
        rest_seconds INTEGER NOT NULL DEFAULT 30,
        exercises_json TEXT NOT NULL DEFAULT '[]',
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL,
        synced INTEGER NOT NULL DEFAULT 0
      )
    ''');

    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_custom_plans_user_updated
      ON $tableCustomPlans (user_id, updated_at DESC)
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tableWorkoutDeletions (
        id TEXT PRIMARY KEY,
        user_id TEXT NOT NULL,
        entity_type TEXT NOT NULL DEFAULT 'log',
        deleted_at INTEGER NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tableWorkoutKv (
        user_id TEXT NOT NULL,
        k TEXT NOT NULL,
        v TEXT NOT NULL,
        updated_at INTEGER NOT NULL,
        synced INTEGER NOT NULL DEFAULT 0,
        PRIMARY KEY (user_id, k)
      )
    ''');
  }

  /// Tự động bổ sung bảng mới và các cột còn thiếu trên file `healthflow.db`
  /// từ các phiên bản cũ mà không làm mất dữ liệu hiện có.
  static Future<void> ensureSchema(Database db) async {
    await create(db);

    final logInfo = await db.rawQuery('PRAGMA table_info($tableWorkoutLogs)');
    final logCols = {for (final row in logInfo) row['name'] as String};

    Future<void> addLogCol(String name, String ddl) async {
      if (logCols.contains(name)) return;
      await db.execute('ALTER TABLE $tableWorkoutLogs ADD COLUMN $name $ddl');
    }

    await addLogCol('duration_seconds', 'INTEGER NOT NULL DEFAULT 0');
    await addLogCol('category', "TEXT NOT NULL DEFAULT 'Khác'");
    await addLogCol('intensity', "TEXT NOT NULL DEFAULT 'moderate'");
    await addLogCol('exercises_completed', 'INTEGER NOT NULL DEFAULT 0');
    await addLogCol('feedback', "TEXT NOT NULL DEFAULT ''");
    await addLogCol('note', "TEXT NOT NULL DEFAULT ''");
    await addLogCol('updated_at', 'INTEGER NOT NULL DEFAULT 0');
    await addLogCol('synced', 'INTEGER NOT NULL DEFAULT 0');

    if (!logCols.contains('updated_at')) {
      await db.execute(
        'UPDATE $tableWorkoutLogs SET updated_at = completed_at '
        'WHERE updated_at = 0',
      );
    }
    if (!logCols.contains('duration_seconds')) {
      await db.execute(
        'UPDATE $tableWorkoutLogs SET duration_seconds = minutes * 60 '
        'WHERE duration_seconds = 0',
      );
    }
  }
}
