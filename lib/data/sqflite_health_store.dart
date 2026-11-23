import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../models/health_metric.dart';
import 'health_store.dart';

/// Lưu chỉ số sức khỏe vào SQLite (sqflite), bền qua các lần mở app.
///
/// Thay thế [InMemoryHealthStore] mà không đổi phần gọi, vì cùng implements
/// [HealthStore]. Cơ sở dữ liệu được mở lười ở lần dùng đầu tiên.
///
/// [path] để trống thì dùng tệp `healthflow.db` trong thư mục cơ sở dữ liệu
/// của ứng dụng. Kiểm thử truyền `inMemoryDatabasePath`.
class SqfliteHealthStore implements HealthStore {
  SqfliteHealthStore({this.path});

  final String? path;

  static const String fileName = 'healthflow.db';
  static const String table = 'health_metrics';
  static const int schemaVersion = 1;

  Future<Database>? _opening;

  Future<Database> get _db => _opening ??= _open();

  Future<Database> _open() async {
    final dbPath = path ?? p.join(await getDatabasesPath(), fileName);
    return openDatabase(
      dbPath,
      version: schemaVersion,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE $table (
            id TEXT PRIMARY KEY,
            user_id TEXT NOT NULL,
            type TEXT NOT NULL,
            value REAL NOT NULL,
            value_secondary REAL,
            recorded_at INTEGER NOT NULL,
            note TEXT NOT NULL DEFAULT ''
          )
        ''');
        await db.execute(
          'CREATE INDEX idx_${table}_user_time '
          'ON $table (user_id, recorded_at DESC)',
        );
      },
      // Khi đổi cấu trúc bảng ở các phiên bản sau, thêm migration vào đây theo
      // từng `oldVersion` thay vì xóa dữ liệu của người dùng.
      // Khi đổi cấu trúc bảng ở các phiên bản sau, thêm migration vào đây theo
      // từng `oldVersion` thay vì xóa dữ liệu của người dùng.
      onUpgrade: (db, oldVersion, newVersion) async {},
    );
  }

  /// Đóng cơ sở dữ liệu (dùng trong kiểm thử).
  Future<void> close() async {
    final opening = _opening;
    _opening = null;
    if (opening != null) await (await opening).close();
  }

  @override
  Future<List<HealthMetric>> byUser(String userId) async {
    final db = await _db;
    final rows = await db.query(
      table,
      where: 'user_id = ?',
      whereArgs: [userId],
      orderBy: 'recorded_at DESC',
    );
    return [for (final row in rows) HealthMetric.fromMap(row)];
  }

  @override
  Future<void> insert(HealthMetric metric) async {
    final db = await _db;
    await db.insert(
      table,
      metric.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  @override
  Future<void> update(HealthMetric metric) async {
    final db = await _db;
    await db.update(
      table,
      metric.toMap(),
      where: 'id = ?',
      whereArgs: [metric.id],
    );
  }

  @override
  Future<void> delete(String id) async {
    final db = await _db;
    await db.delete(table, where: 'id = ?', whereArgs: [id]);
  }

  @override
  Future<void> seedIfEmpty(String userId) async {
    final db = await _db;
    await db.transaction((txn) async {
      final count = Sqflite.firstIntValue(await txn.rawQuery(
        'SELECT COUNT(*) FROM $table WHERE user_id = ?',
        [userId],
      ));
      if ((count ?? 0) > 0) return;
      final batch = txn.batch();
      for (final metric in InMemoryHealthStore.seedFor(userId)) {
        batch.insert(
          table,
          metric.toMap(),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
      await batch.commit(noResult: true);
    });
  }
}
