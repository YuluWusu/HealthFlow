import 'package:sqflite/sqflite.dart';

/// Bảng dành cho module Tập luyện (thành viên phụ trách Tập luyện).
///
/// Khớp với `Workout.toMap()` và `WorkoutLog.toMap()` trong `lib/models/workout.dart`,
/// kèm `updated_at` và `synced`.
class WorkoutTables {
  WorkoutTables._();

  static const String tableWorkouts = 'workouts';
  static const String tableWorkoutLogs = 'workout_logs';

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
        updated_at INTEGER NOT NULL,
        synced INTEGER NOT NULL DEFAULT 0
      )
    ''');

    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_workout_logs_user_time
      ON $tableWorkoutLogs (user_id, completed_at DESC)
    ''');
  }
}
