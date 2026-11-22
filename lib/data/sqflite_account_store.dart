import 'package:sqflite/sqflite.dart';

import '../models/user.dart';
import 'account_store.dart';
import 'db/db_conventions.dart';
import 'db/tables/core_tables.dart';

/// Lưu trữ tài khoản người dùng bằng SQLite (`users` table).
///
/// Dữ liệu tài khoản được giữ lại sau khi tắt ứng dụng. Nếu chưa có tài khoản
/// dùng thử (`minhanh@gmail.com`), store tự động seed một lần khi khởi tạo.
class SqfliteAccountStore implements AccountStore {
  SqfliteAccountStore(this._db);

  final Database _db;

  /// Tạo sẵn tài khoản mẫu nếu chưa tồn tại trong SQLite.
  Future<void> ensureDemoSeeded() async {
    final existing = await findByEmail(InMemoryAccountStore.demoEmail);
    if (existing != null) return;
    await insert(InMemoryAccountStore.createDemoUser());
  }

  @override
  Future<List<User>> all() async {
    final rows = await _db.query(
      CoreTables.tableUsers,
      orderBy: 'created_at DESC',
    );
    return rows.map(User.fromMap).toList();
  }

  @override
  Future<User?> findByEmail(String email) async {
    final mail = email.trim().toLowerCase();
    final rows = await _db.query(
      CoreTables.tableUsers,
      where: 'LOWER(email) = ?',
      whereArgs: [mail],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return User.fromMap(rows.first);
  }

  @override
  Future<User?> findById(String id) async {
    final rows = await _db.query(
      CoreTables.tableUsers,
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return User.fromMap(rows.first);
  }

  @override
  Future<void> insert(User user) async {
    final row = withSyncMeta({
      ...user.toMap(),
      'email': user.email.trim().toLowerCase(),
    });
    await _db.insert(
      CoreTables.tableUsers,
      row,
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  @override
  Future<void> update(User user) async {
    final row = withSyncMeta({
      ...user.toMap(),
      'email': user.email.trim().toLowerCase(),
    });
    final updated = await _db.update(
      CoreTables.tableUsers,
      row,
      where: 'id = ?',
      whereArgs: [user.id],
    );
    if (updated == 0) {
      await _db.insert(
        CoreTables.tableUsers,
        row,
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
  }

  @override
  Future<void> delete(String id) async {
    await _db.delete(
      CoreTables.tableUsers,
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  /// Đánh dấu bản ghi đã đồng bộ lên Cloud Firestore.
  Future<void> markSynced(String id) async {
    await _db.update(
      CoreTables.tableUsers,
      {kColSynced: 1},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  /// Các bản ghi tài khoản chưa đồng bộ lên Firestore.
  Future<List<User>> unsynced() async {
    final rows = await _db.query(
      CoreTables.tableUsers,
      where: '$kColSynced = 0',
    );
    return rows.map(User.fromMap).toList();
  }
}
