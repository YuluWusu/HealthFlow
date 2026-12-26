import 'package:sqflite/sqflite.dart';

import '../models/health_metric.dart';
import 'db/db_conventions.dart';
import 'db/tables/health_tables.dart';
import 'health_remote.dart';
import 'health_store.dart';

/// Lưu chỉ số sức khỏe vào SQLite (sqflite), bền qua các lần mở app.
///
/// Dùng chung [Database] của `AppDatabase` (bảng `health_metrics` được tạo ở
/// `HealthTables`), giống cách `SqfliteAccountStore` hoạt động. Thay thế
/// [InMemoryHealthStore] mà không đổi phần gọi vì cùng implements
/// [HealthStore].
///
/// Cột `synced`: [pending] (0) có thay đổi chưa lên cloud, [clean] (1) đã khớp
/// cloud, [seed] (2) số liệu mẫu không đẩy lên cloud. Xóa một chỉ số sẽ để lại
/// một dòng trong bảng `health_metric_deletions` để lần đồng bộ sau xóa nốt
/// trên Firestore, kể cả khi lúc xóa đang mất mạng.
class SqfliteHealthStore implements HealthStore {
  SqfliteHealthStore(this._db);

  final Database _db;

  static const String table = HealthTables.tableHealthMetrics;
  static const String deletions = HealthTables.tableHealthDeletions;

  static const int pending = 0;
  static const int clean = 1;
  static const int seed = 2;

  /// Tiền tố id của chỉ số dẫn xuất (BMI), luôn tính lại từ cân nặng nên
  /// không cần đồng bộ.
  static bool isDerivedId(String id) => id.startsWith('bmi_');

  Map<String, Object?> _row(HealthMetric metric, {int synced = pending}) =>
      withSyncMeta(metric.toMap(), synced: false)..[kColSynced] = synced;

  @override
  Future<List<HealthMetric>> byUser(String userId) async {
    final rows = await _db.query(
      table,
      where: '$kColUserId = ?',
      whereArgs: [userId],
      orderBy: 'recorded_at DESC',
    );
    return [for (final row in rows) HealthMetric.fromMap(row)];
  }

  @override
  Future<void> insert(HealthMetric metric) async {
    await _db.transaction((txn) async {
      // Ghi lại cùng id sau khi xóa thì không còn là "đã xóa".
      await txn.delete(deletions, where: '$kColId = ?', whereArgs: [metric.id]);
      await txn.insert(
        table,
        _row(metric),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    });
  }

  @override
  Future<void> update(HealthMetric metric) async {
    await _db.update(
      table,
      _row(metric),
      where: '$kColId = ? AND $kColUserId = ?',
      whereArgs: [metric.id, metric.userId],
    );
  }

  @override
  Future<void> delete(String id) async {
    await _db.transaction((txn) async {
      final rows = await txn.query(
        table,
        columns: [kColUserId],
        where: '$kColId = ?',
        whereArgs: [id],
        limit: 1,
      );
      if (rows.isEmpty) return;
      final ownerId = rows.first[kColUserId] as String;
      await txn.delete(
        table,
        where: '$kColId = ? AND $kColUserId = ?',
        whereArgs: [id, ownerId],
      );
      if (isDerivedId(id)) return;
      await txn.insert(
        deletions,
        {
          kColId: id,
          kColUserId: ownerId,
          'deleted_at': nowEpochMs(),
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    });
  }

  @override
  Future<void> seedIfEmpty(String userId) async {
    await _db.transaction((txn) async {
      final count = Sqflite.firstIntValue(await txn.rawQuery(
        'SELECT COUNT(*) FROM $table WHERE $kColUserId = ?',
        [userId],
      ));
      if ((count ?? 0) > 0) return;
      final batch = txn.batch();
      for (final metric in InMemoryHealthStore.seedFor(userId)) {
        batch.insert(
          table,
          _row(metric, synced: seed),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
      await batch.commit(noResult: true);
    });
  }

  // ---------------------------------------------------------------------
  // Hỗ trợ đồng bộ
  // ---------------------------------------------------------------------

  /// Id người dùng sở hữu chỉ số [id], `null` nếu không tồn tại.
  Future<String?> userIdOf(String id) async {
    final rows = await _db.query(
      table,
      columns: [kColUserId],
      where: '$kColId = ?',
      whereArgs: [id],
      limit: 1,
    );
    return rows.isEmpty ? null : rows.first[kColUserId] as String;
  }

  /// Các chỉ số của [userId] có thay đổi chưa đẩy lên cloud, kèm `updated_at`.
  Future<List<TimedMetric>> unsyncedWithTime(String userId) async {
    final rows = await _db.query(
      table,
      where: '$kColUserId = ? AND $kColSynced = ?',
      whereArgs: [userId, pending],
      orderBy: 'recorded_at DESC',
    );
    return [
      for (final row in rows)
        TimedMetric(
          HealthMetric.fromMap(row),
          (row[kColUpdatedAt] as num).toInt(),
        ),
    ];
  }

  Future<List<HealthMetric>> unsyncedByUser(String userId) async {
    return [for (final t in await unsyncedWithTime(userId)) t.metric];
  }

  /// Đánh dấu đã đồng bộ, chỉ khi bản ghi chưa bị sửa tiếp trong lúc đang đẩy
  /// (so khớp `updated_at`), tránh làm mất thay đổi mới.
  Future<void> markSynced(Iterable<TimedMetric> items) async {
    final batch = _db.batch();
    for (final item in items) {
      batch.update(
        table,
        {kColSynced: clean},
        where: '$kColId = ? AND $kColUpdatedAt = ?',
        whereArgs: [item.metric.id, item.updatedAt],
      );
    }
    await batch.commit(noResult: true);
  }

  /// Đánh dấu toàn bộ chỉ số đang chờ của [userId] là đã đồng bộ.
  Future<void> markAllSynced(String userId) async {
    await _db.update(
      table,
      {kColSynced: clean},
      where: '$kColUserId = ? AND $kColSynced = ?',
      whereArgs: [userId, pending],
    );
  }

  /// Id các chỉ số đã xóa trên máy nhưng chưa xóa trên cloud.
  Future<List<String>> pendingDeletes(String userId) async {
    final rows = await _db.query(
      deletions,
      columns: [kColId],
      where: '$kColUserId = ?',
      whereArgs: [userId],
    );
    return [for (final row in rows) row[kColId] as String];
  }

  Future<void> clearPendingDeletes(Iterable<String> ids) async {
    final batch = _db.batch();
    for (final id in ids) {
      batch.delete(deletions, where: '$kColId = ?', whereArgs: [id]);
    }
    await batch.commit(noResult: true);
  }

  /// Gộp một chỉ số từ cloud vào máy theo nguyên tắc "bản mới hơn thắng".
  ///
  /// Trả về `true` nếu đã ghi. Không ghi khi: bản trên máy còn chờ đẩy lên
  /// (máy thắng), bản trên máy mới hơn hoặc bằng, chỉ số đã bị xóa trên máy,
  /// hoặc là số liệu mẫu cũ của cloud mà máy này không có.
  Future<bool> mergeRemote(HealthMetric metric, int remoteUpdatedAt) async {
    final deleted = await _db.query(
      deletions,
      columns: [kColId],
      where: '$kColId = ?',
      whereArgs: [metric.id],
      limit: 1,
    );
    if (deleted.isNotEmpty) return false;

    final existing = await _db.query(
      table,
      columns: [kColSynced, kColUpdatedAt],
      where: '$kColId = ?',
      whereArgs: [metric.id],
      limit: 1,
    );
    if (existing.isEmpty) {
      if (metric.id.startsWith('seed-')) return false;
    } else {
      final synced = (existing.first[kColSynced] as num).toInt();
      final updatedAt = (existing.first[kColUpdatedAt] as num).toInt();
      if (synced == pending) return false;
      if (synced == clean && updatedAt >= remoteUpdatedAt) return false;
    }

    await _db.insert(
      table,
      withSyncMeta(metric.toMap(), updatedAt: remoteUpdatedAt)
        ..[kColSynced] = clean,
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    return true;
  }

  /// Xóa trên máy những chỉ số đã đồng bộ nhưng không còn trên cloud (đã bị
  /// xóa ở thiết bị khác). Trả về số bản ghi đã xóa.
  Future<int> deleteSyncedMissingFrom(
    String userId,
    Set<String> remoteIds,
  ) async {
    final rows = await _db.query(
      table,
      columns: [kColId],
      where: '$kColUserId = ? AND $kColSynced = ?',
      whereArgs: [userId, clean],
    );
    var removed = 0;
    for (final row in rows) {
      final id = row[kColId] as String;
      if (isDerivedId(id) || remoteIds.contains(id)) continue;
      removed += await _db.delete(table, where: '$kColId = ?', whereArgs: [id]);
    }
    return removed;
  }

  /// Xóa số liệu mẫu chưa bị chỉnh sửa, dùng khi cloud đã có dữ liệu thật.
  Future<int> deleteUntouchedSeeds(String userId) {
    return _db.delete(
      table,
      where: '$kColUserId = ? AND $kColSynced = ?',
      whereArgs: [userId, seed],
    );
  }
}