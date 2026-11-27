import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import 'db_conventions.dart';
import 'tables/core_tables.dart';
import 'tables/health_tables.dart';
import 'tables/nutrition_tables.dart';
import 'tables/workout_tables.dart';

/// Điểm khởi tạo cơ sở dữ liệu SQLite dùng chung cho toàn bộ ứng dụng.
///
/// Mỗi module có một file riêng trong `lib/data/db/tables/` để các thành viên
/// chỉnh sửa độc lập mà không gây xung đột khi merge Git.
class AppDatabase {
  AppDatabase._();

  static final AppDatabase instance = AppDatabase._();

  Database? _database;
  Future<Database>? _opening;

  bool get isOpen => _database != null && _database!.isOpen;

  /// Mở (hoặc trả về kết nối đang mở) tới file `healthflow.db` mặc định.
  Future<Database> get database {
    final existing = _database;
    if (existing != null && existing.isOpen) {
      return Future.value(existing);
    }
    return _opening ??= _openDefault();
  }

  Future<Database> _openDefault() async {
    try {
      final dbDir = await getDatabasesPath();
      final dbPath = p.join(dbDir, kDbName);
      final db = await openDatabase(
        dbPath,
        version: kDbVersion,
        onCreate: (db, version) => createAllTables(db),
        onUpgrade: (db, oldVersion, newVersion) => upgradeTables(db, oldVersion, newVersion),
        onOpen: _ensureAllSchemas,
      );
      _database = db;
      return db;
    } finally {
      _opening = null;
    }
  }

  /// Mở một database độc lập (dùng cho kiểm thử với `sqflite_common_ffi`
  /// hoặc `inMemoryDatabasePath`).
  Future<Database> openCustom({
    required DatabaseFactory factory,
    String path = inMemoryDatabasePath,
    int version = kDbVersion,
  }) async {
    final db = await factory.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: version,
        onCreate: (db, v) => createAllTables(db),
        onUpgrade: (db, oldV, newV) => upgradeTables(db, oldV, newV),
        onOpen: _ensureAllSchemas,
      ),
    );
    _database = db;
    return db;
  }

  /// Đảm bảo mọi bảng và cột mới đều tồn tại kể cả với file DB cũ.
  static Future<void> _ensureAllSchemas(Database db) async {
    await CoreTables.ensureSchema(db);
    await HealthTables.ensureSchema(db);
    await WorkoutTables.ensureSchema(db);
    await NutritionTables.ensureSchema(db);
  }

  /// Tạo toàn bộ bảng của cả 4 module.
  static Future<void> createAllTables(Database db) async {
    await CoreTables.create(db);
    await HealthTables.create(db);
    await WorkoutTables.create(db);
    await NutritionTables.create(db);
  }

  /// Nâng cấp schema an toàn khi tăng [kDbVersion].
  static Future<void> upgradeTables(
    Database db,
    int oldVersion,
    int newVersion,
  ) async {
    // Mọi bảng đều dùng CREATE TABLE IF NOT EXISTS nên an toàn khi chạy lại.
    await createAllTables(db);
  }

  Future<void> close() async {
    final db = _database;
    _database = null;
    _opening = null;
    if (db != null && db.isOpen) {
      await db.close();
    }
  }
}