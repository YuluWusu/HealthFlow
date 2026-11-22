import 'package:sqflite/sqflite.dart';

/// Bảng dành cho module Chỉ số sức khỏe (thành viên phụ trách Sức khỏe).
///
/// Khớp với `HealthMetric.toMap()` trong `lib/models/health_metric.dart`,
/// kèm 2 cột chuẩn `updated_at` và `synced` để đồng bộ Firebase.
class HealthTables {
  HealthTables._();

  static const String tableHealthMetrics = 'health_metrics';

  static Future<void> create(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tableHealthMetrics (
        id TEXT PRIMARY KEY,
        user_id TEXT NOT NULL,
        type TEXT NOT NULL,
        value REAL NOT NULL,
        value_secondary REAL,
        recorded_at INTEGER NOT NULL,
        note TEXT NOT NULL DEFAULT '',
        updated_at INTEGER NOT NULL,
        synced INTEGER NOT NULL DEFAULT 0
      )
    ''');

    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_health_metrics_user_time
      ON $tableHealthMetrics (user_id, recorded_at DESC)
    ''');
  }
}
