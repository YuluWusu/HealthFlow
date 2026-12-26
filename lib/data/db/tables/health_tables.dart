import 'package:sqflite/sqflite.dart';

/// Bảng dành cho module Chỉ số sức khỏe (thành viên phụ trách Sức khỏe).
///
/// Khớp với `HealthMetric.toMap()` trong `lib/models/health_metric.dart`,
/// kèm 2 cột chuẩn `updated_at` và `synced` để đồng bộ Firebase.
///
/// Ý nghĩa cột `synced`:
/// * `0` — có thay đổi chưa đẩy lên Firestore (sẽ được tự động đẩy);
/// * `1` — đã khớp với Firestore;
/// * `2` — số liệu mẫu khởi tạo, không đẩy lên cloud cho tới khi người dùng sửa.
class HealthTables {
  HealthTables._();

  static const String tableHealthMetrics = 'health_metrics';

  /// Hàng đợi các chỉ số đã bị xóa trên máy nhưng chưa xóa trên Firestore.
  static const String tableHealthDeletions = 'health_metric_deletions';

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
        source TEXT NOT NULL DEFAULT 'manual',
        updated_at INTEGER NOT NULL,
        synced INTEGER NOT NULL DEFAULT 0
      )
    ''');

    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_health_metrics_user_time
      ON $tableHealthMetrics (user_id, recorded_at DESC)
    ''');

    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_health_metrics_user_type_time
      ON $tableHealthMetrics (user_id, type, recorded_at DESC)
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tableHealthDeletions (
        id TEXT PRIMARY KEY,
        user_id TEXT NOT NULL,
        deleted_at INTEGER NOT NULL
      )
    ''');
  }

  /// Tự sửa schema của DB cũ: `CREATE TABLE IF NOT EXISTS` không thêm cột còn
  /// thiếu, nên nếu máy từng tạo bảng `health_metrics` từ bản cũ (thiếu
  /// `updated_at`, `synced`...) thì mọi lệnh ghi sẽ lỗi. Chạy mỗi lần mở DB,
  /// chỉ tốn một câu PRAGMA khi schema đã đủ.
  static Future<void> ensureSchema(Database db) async {
    await create(db);

    final info = await db.rawQuery('PRAGMA table_info($tableHealthMetrics)');
    final columns = {for (final row in info) row['name'] as String};

    Future<void> addColumn(String name, String ddl) async {
      if (columns.contains(name)) return;
      await db.execute(
        'ALTER TABLE $tableHealthMetrics ADD COLUMN $name $ddl',
      );
    }

    await addColumn('value_secondary', 'REAL');
    await addColumn('note', "TEXT NOT NULL DEFAULT ''");
    await addColumn('source', "TEXT NOT NULL DEFAULT 'manual'");
    await addColumn('updated_at', 'INTEGER NOT NULL DEFAULT 0');
    await addColumn('synced', 'INTEGER NOT NULL DEFAULT 0');

    if (!columns.contains('updated_at')) {
      await db.execute(
        'UPDATE $tableHealthMetrics SET updated_at = recorded_at '
        'WHERE updated_at = 0',
      );
    }
  }
}