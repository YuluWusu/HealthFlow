import 'package:sqflite/sqflite.dart';

import '../models/workout.dart';
import 'db/db_conventions.dart';
import 'db/tables/workout_tables.dart';
import 'workout_remote.dart';
import 'workout_store.dart';

/// Kho lưu trữ Tập luyện bền vững trên SQLite (`healthflow.db`).
///
/// Tuân thủ đúng quy ước dùng chung của nhóm trong `db_conventions.dart`:
/// * `synced = 0` ([pending]): có thay đổi cục bộ chưa đẩy lên Cloud Firestore.
/// * `synced = 1` ([clean]): đã khớp với Cloud Firestore.
/// * `synced = 2` ([seed]): dữ liệu mẫu khởi tạo, không đẩy lên cloud trừ khi
///   người dùng chỉnh sửa.
/// * Mọi thao tác xóa ghi lại dấu vết vào bảng `workout_deletions` để đồng bộ
///   xóa lên Firestore ngay cả khi lúc xóa thiết bị đang mất mạng.
class SqfliteWorkoutStore implements WorkoutStore {
  SqfliteWorkoutStore(this._db);

  final Database _db;

  static const String tableCatalog = WorkoutTables.tableWorkouts;
  static const String tableLogs = WorkoutTables.tableWorkoutLogs;
  static const String tablePlans = WorkoutTables.tableCustomPlans;
  static const String tableDeletions = WorkoutTables.tableWorkoutDeletions;
  static const String tableKv = WorkoutTables.tableWorkoutKv;

  static const String entityLog = 'log';
  static const String entityPlan = 'plan';

  static const int pending = 0;
  static const int clean = 1;
  static const int seed = 2;

  Future<void>? _schemaReady;

  Future<void> _ensureReady() {
    return _schemaReady ??= _initSchemaAndCatalog();
  }

  Future<void> _initSchemaAndCatalog() async {
    await WorkoutTables.ensureSchema(_db);
    final seedItems = InMemoryWorkoutStore.seedCatalog();
    final batch = _db.batch();
    for (final w in seedItems) {
      batch.insert(
        tableCatalog,
        withSyncMeta(w.toMap(), synced: true)..[kColSynced] = seed,
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
    }
    await batch.commit(noResult: true);
  }

  Map<String, Object?> _logRow(WorkoutLog log, {int synced = pending}) =>
      withSyncMeta(log.toMap(), synced: false)..[kColSynced] = synced;

  Map<String, Object?> _planRow(
    CustomWorkoutPlan plan, {
    int synced = pending,
  }) =>
      withSyncMeta(plan.toMap(), synced: false)..[kColSynced] = synced;

  // ── Danh mục gợi ý ─────────────────────────────────────────────────────────

  @override
  Future<List<Workout>> catalog() async {
    await _ensureReady();
    final seeds = InMemoryWorkoutStore.seedCatalog();
    final seedById = {for (final w in seeds) w.id: w};
    final rows = await _db.query(tableCatalog);
    if (rows.isEmpty) return seeds;

    final out = <Workout>[];
    final seen = <String>{};
    for (final s in seeds) {
      seen.add(s.id);
      out.add(s);
    }
    for (final r in rows) {
      final id = r['id'] as String;
      if (seen.add(id) && !seedById.containsKey(id)) {
        out.add(Workout.fromMap(r));
      }
    }
    return out;
  }

  @override
  Future<Workout?> findWorkout(String workoutId) async {
    await _ensureReady();
    for (final s in InMemoryWorkoutStore.seedCatalog()) {
      if (s.id == workoutId) return s;
    }
    final rows = await _db.query(
      tableCatalog,
      where: '$kColId = ?',
      whereArgs: [workoutId],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return Workout.fromMap(rows.first);
  }

  // ── Nhật ký buổi tập (`workout_logs`) ──────────────────────────────────────

  @override
  Future<List<WorkoutLog>> logsByDay(String userId, DateTime day) async {
    final start = DateTime(day.year, day.month, day.day);
    final end = DateTime(day.year, day.month, day.day + 1);
    await _ensureReady();
    final rows = await _db.query(
      tableLogs,
      where: '$kColUserId = ? AND completed_at >= ? AND completed_at < ?',
      whereArgs: [
        userId,
        start.millisecondsSinceEpoch,
        end.millisecondsSinceEpoch,
      ],
      orderBy: 'completed_at DESC',
    );
    return [for (final row in rows) WorkoutLog.fromMap(row)];
  }

  @override
  Future<List<WorkoutLog>> logsByUser(String userId) async {
    await _ensureReady();
    final rows = await _db.query(
      tableLogs,
      where: '$kColUserId = ?',
      whereArgs: [userId],
      orderBy: 'completed_at DESC',
    );
    return [for (final row in rows) WorkoutLog.fromMap(row)];
  }

  @override
  Future<List<WorkoutLog>> logsInRange(
    String userId,
    DateTime from,
    DateTime to,
  ) async {
    final start = DateTime(from.year, from.month, from.day);
    final endExclusive = DateTime(to.year, to.month, to.day + 1);
    await _ensureReady();
    final rows = await _db.query(
      tableLogs,
      where: '$kColUserId = ? AND completed_at >= ? AND completed_at < ?',
      whereArgs: [
        userId,
        start.millisecondsSinceEpoch,
        endExclusive.millisecondsSinceEpoch,
      ],
      orderBy: 'completed_at DESC',
    );
    return [for (final row in rows) WorkoutLog.fromMap(row)];
  }

  @override
  Future<void> insertLog(WorkoutLog log) async {
    await _ensureReady();
    await _db.transaction((txn) async {
      await txn.delete(
        tableDeletions,
        where: '$kColId = ? AND entity_type = ?',
        whereArgs: [log.id, entityLog],
      );
      await txn.insert(
        tableLogs,
        _logRow(log),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    });
  }

  @override
  Future<void> updateLog(WorkoutLog log) async {
    await _ensureReady();
    final updated = await _db.update(
      tableLogs,
      _logRow(log),
      where: '$kColId = ? AND $kColUserId = ?',
      whereArgs: [log.id, log.userId],
    );
    if (updated == 0) {
      await insertLog(log);
    }
  }

  @override
  Future<void> deleteLog(String logId) async {
    await _ensureReady();
    await _db.transaction((txn) async {
      final rows = await txn.query(
        tableLogs,
        columns: [kColUserId, kColSynced],
        where: '$kColId = ?',
        whereArgs: [logId],
        limit: 1,
      );
      if (rows.isEmpty) return;
      final ownerId = rows.first[kColUserId] as String;
      await txn.delete(
        tableLogs,
        where: '$kColId = ? AND $kColUserId = ?',
        whereArgs: [logId, ownerId],
      );
      final synced = (rows.first[kColSynced] as num?)?.toInt() ?? pending;
      if (synced == seed) return;
      await txn.insert(
        tableDeletions,
        {
          kColId: logId,
          kColUserId: ownerId,
          'entity_type': entityLog,
          'deleted_at': nowEpochMs(),
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    });
  }

  // ── Chương trình tùy chỉnh (`custom_workout_plans`) ────────────────────────

  @override
  Future<List<CustomWorkoutPlan>> customPlans(String userId) async {
    await _ensureReady();
    final rows = await _db.query(
      tablePlans,
      where: '$kColUserId = ?',
      whereArgs: [userId],
      orderBy: 'updated_at DESC',
    );
    return [for (final row in rows) CustomWorkoutPlan.fromMap(row)];
  }

  @override
  Future<void> saveCustomPlan(CustomWorkoutPlan plan) async {
    await _ensureReady();
    await _db.transaction((txn) async {
      await txn.delete(
        tableDeletions,
        where: '$kColId = ? AND entity_type = ?',
        whereArgs: [plan.id, entityPlan],
      );
      await txn.insert(
        tablePlans,
        _planRow(plan),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    });
  }

  @override
  Future<void> deleteCustomPlan(String planId) async {
    await _ensureReady();
    await _db.transaction((txn) async {
      final rows = await txn.query(
        tablePlans,
        columns: [kColUserId, kColSynced],
        where: '$kColId = ?',
        whereArgs: [planId],
        limit: 1,
      );
      if (rows.isEmpty) return;
      final ownerId = rows.first[kColUserId] as String;
      await txn.delete(
        tablePlans,
        where: '$kColId = ? AND $kColUserId = ?',
        whereArgs: [planId, ownerId],
      );
      final synced = (rows.first[kColSynced] as num?)?.toInt() ?? pending;
      if (synced == seed) return;
      await txn.insert(
        tableDeletions,
        {
          kColId: planId,
          kColUserId: ownerId,
          'entity_type': entityPlan,
          'deleted_at': nowEpochMs(),
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    });
  }

  // ── Cài đặt mục tiêu cá nhân (`workout_kv`) ────────────────────────────────

  @override
  Future<String?> getSetting(String userId, String key) async {
    await _ensureReady();
    final rows = await _db.query(
      tableKv,
      columns: ['v'],
      where: '$kColUserId = ? AND k = ?',
      whereArgs: [userId, key],
      limit: 1,
    );
    return rows.isEmpty ? null : rows.first['v'] as String?;
  }

  @override
  Future<void> setSetting(String userId, String key, String value) async {
    await _ensureReady();
    await _db.insert(
      tableKv,
      withSyncMeta({
        kColUserId: userId,
        'k': key,
        'v': value,
      }),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  // ── Seed cho tài khoản demo / người dùng mới ───────────────────────────────

  @override
  Future<void> seedIfEmpty(String userId) async {
    await _ensureReady();
    await _db.transaction((txn) async {
      final logCount = Sqflite.firstIntValue(
        await txn.rawQuery(
          'SELECT COUNT(*) FROM $tableLogs WHERE $kColUserId = ?',
          [userId],
        ),
      );
      if ((logCount ?? 0) == 0) {
        final batch = txn.batch();
        for (final log in InMemoryWorkoutStore.seedLogsFor(userId)) {
          batch.insert(
            tableLogs,
            _logRow(log, synced: seed),
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        }
        await batch.commit(noResult: true);
      }

      final planCount = Sqflite.firstIntValue(
        await txn.rawQuery(
          'SELECT COUNT(*) FROM $tablePlans WHERE $kColUserId = ?',
          [userId],
        ),
      );
      if ((planCount ?? 0) == 0) {
        final batch = txn.batch();
        for (final plan in InMemoryWorkoutStore.seedPlansFor(userId)) {
          batch.insert(
            tablePlans,
            _planRow(plan, synced: seed),
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        }
        await batch.commit(noResult: true);
      }
    });
  }

  /// Khởi tạo sẵn 1 chương trình tập mẫu cho người dùng bất kỳ nếu chưa có
  /// chương trình tự tạo nào (đánh dấu `seed` để không đẩy rác lên cloud).
  Future<void> seedStarterPlanIfEmpty(String userId) async {
    await _ensureReady();
    final planCount = Sqflite.firstIntValue(
      await _db.rawQuery(
        'SELECT COUNT(*) FROM $tablePlans WHERE $kColUserId = ?',
        [userId],
      ),
    );
    final deletedStarter = await _db.query(
      tableDeletions,
      columns: [kColId],
      where: '$kColUserId = ? AND entity_type = ?',
      whereArgs: [userId, entityPlan],
      limit: 1,
    );
    if ((planCount ?? 0) > 0 || deletedStarter.isNotEmpty) return;

    for (final plan in InMemoryWorkoutStore.seedPlansFor(userId)) {
      await _db.insert(
        tablePlans,
        _planRow(plan, synced: seed),
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
    }
  }

  // ── Hỗ trợ đồng bộ hai chiều với Cloud Firestore ───────────────────────────

  Future<String?> userIdOfLog(String logId) async {
    await _ensureReady();
    final rows = await _db.query(
      tableLogs,
      columns: [kColUserId],
      where: '$kColId = ?',
      whereArgs: [logId],
      limit: 1,
    );
    return rows.isEmpty ? null : rows.first[kColUserId] as String?;
  }

  Future<String?> userIdOfPlan(String planId) async {
    await _ensureReady();
    final rows = await _db.query(
      tablePlans,
      columns: [kColUserId],
      where: '$kColId = ?',
      whereArgs: [planId],
      limit: 1,
    );
    return rows.isEmpty ? null : rows.first[kColUserId] as String?;
  }

  Future<List<TimedWorkoutLog>> unsyncedLogsWithTime(String userId) async {
    await _ensureReady();
    final rows = await _db.query(
      tableLogs,
      where: '$kColUserId = ? AND $kColSynced = ?',
      whereArgs: [userId, pending],
      orderBy: 'completed_at DESC',
    );
    return [
      for (final row in rows)
        TimedWorkoutLog(
          WorkoutLog.fromMap(row),
          (row[kColUpdatedAt] as num).toInt(),
        ),
    ];
  }

  Future<List<WorkoutLog>> unsyncedLogsByUser(String userId) async {
    return [for (final t in await unsyncedLogsWithTime(userId)) t.log];
  }

  Future<List<TimedWorkoutPlan>> unsyncedPlansWithTime(String userId) async {
    await _ensureReady();
    final rows = await _db.query(
      tablePlans,
      where: '$kColUserId = ? AND $kColSynced = ?',
      whereArgs: [userId, pending],
      orderBy: 'updated_at DESC',
    );
    return [
      for (final row in rows)
        TimedWorkoutPlan(
          CustomWorkoutPlan.fromMap(row),
          (row[kColUpdatedAt] as num).toInt(),
        ),
    ];
  }

  Future<List<TimedWorkoutKv>> unsyncedSettingsWithTime(String userId) async {
    await _ensureReady();
    final rows = await _db.query(
      tableKv,
      where: '$kColUserId = ? AND $kColSynced = ?',
      whereArgs: [userId, pending],
    );
    return [
      for (final row in rows)
        TimedWorkoutKv(
          row['k'] as String,
          row['v'] as String,
          (row[kColUpdatedAt] as num).toInt(),
        ),
    ];
  }

  Future<void> markLogsSynced(Iterable<TimedWorkoutLog> items) async {
    await _ensureReady();
    final batch = _db.batch();
    for (final item in items) {
      batch.update(
        tableLogs,
        {kColSynced: clean},
        where: '$kColId = ? AND $kColUpdatedAt = ?',
        whereArgs: [item.log.id, item.updatedAt],
      );
    }
    await batch.commit(noResult: true);
  }

  Future<void> markPlansSynced(Iterable<TimedWorkoutPlan> items) async {
    await _ensureReady();
    final batch = _db.batch();
    for (final item in items) {
      batch.update(
        tablePlans,
        {kColSynced: clean},
        where: '$kColId = ? AND $kColUpdatedAt = ?',
        whereArgs: [item.plan.id, item.updatedAt],
      );
    }
    await batch.commit(noResult: true);
  }

  Future<void> markSettingsSynced(
    String userId,
    Iterable<TimedWorkoutKv> items,
  ) async {
    await _ensureReady();
    final batch = _db.batch();
    for (final item in items) {
      batch.update(
        tableKv,
        {kColSynced: clean},
        where: '$kColUserId = ? AND k = ? AND $kColUpdatedAt = ?',
        whereArgs: [userId, item.key, item.updatedAt],
      );
    }
    await batch.commit(noResult: true);
  }

  Future<void> markAllSynced(String userId) async {
    await _ensureReady();
    final batch = _db.batch();
    batch.update(
      tableLogs,
      {kColSynced: clean},
      where: '$kColUserId = ? AND $kColSynced = ?',
      whereArgs: [userId, pending],
    );
    batch.update(
      tablePlans,
      {kColSynced: clean},
      where: '$kColUserId = ? AND $kColSynced = ?',
      whereArgs: [userId, pending],
    );
    batch.update(
      tableKv,
      {kColSynced: clean},
      where: '$kColUserId = ? AND $kColSynced = ?',
      whereArgs: [userId, pending],
    );
    await batch.commit(noResult: true);
  }

  Future<List<String>> pendingDeletes(
    String userId, {
    required String entityType,
  }) async {
    await _ensureReady();
    final rows = await _db.query(
      tableDeletions,
      columns: [kColId],
      where: '$kColUserId = ? AND entity_type = ?',
      whereArgs: [userId, entityType],
    );
    return [for (final row in rows) row[kColId] as String];
  }

  Future<void> clearPendingDeletes(
    Iterable<String> ids, {
    required String entityType,
  }) async {
    await _ensureReady();
    final batch = _db.batch();
    for (final id in ids) {
      batch.delete(
        tableDeletions,
        where: '$kColId = ? AND entity_type = ?',
        whereArgs: [id, entityType],
      );
    }
    await batch.commit(noResult: true);
  }

  /// Gộp một `WorkoutLog` từ cloud theo nguyên tắc "bản mới hơn thắng".
  Future<bool> mergeRemoteLog(WorkoutLog log, int remoteUpdatedAt) async {
    await _ensureReady();
    final deleted = await _db.query(
      tableDeletions,
      columns: [kColId],
      where: '$kColId = ? AND entity_type = ?',
      whereArgs: [log.id, entityLog],
      limit: 1,
    );
    if (deleted.isNotEmpty) return false;

    final existing = await _db.query(
      tableLogs,
      columns: [kColSynced, kColUpdatedAt],
      where: '$kColId = ?',
      whereArgs: [log.id],
      limit: 1,
    );
    if (existing.isEmpty) {
      if (log.id.startsWith('seed-')) return false;
    } else {
      final synced = (existing.first[kColSynced] as num).toInt();
      final updatedAt = (existing.first[kColUpdatedAt] as num).toInt();
      if (synced == pending) return false;
      if (synced == clean && updatedAt >= remoteUpdatedAt) return false;
    }

    await _db.insert(
      tableLogs,
      withSyncMeta(log.toMap(), updatedAt: remoteUpdatedAt)..[kColSynced] = clean,
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    return true;
  }

  /// Gộp một `CustomWorkoutPlan` từ cloud theo nguyên tắc "bản mới hơn thắng".
  Future<bool> mergeRemotePlan(
    CustomWorkoutPlan plan,
    int remoteUpdatedAt,
  ) async {
    await _ensureReady();
    final deleted = await _db.query(
      tableDeletions,
      columns: [kColId],
      where: '$kColId = ? AND entity_type = ?',
      whereArgs: [plan.id, entityPlan],
      limit: 1,
    );
    if (deleted.isNotEmpty) return false;

    final existing = await _db.query(
      tablePlans,
      columns: [kColSynced, kColUpdatedAt],
      where: '$kColId = ?',
      whereArgs: [plan.id],
      limit: 1,
    );
    if (existing.isEmpty) {
      if (plan.id.startsWith('seed-')) return false;
    } else {
      final synced = (existing.first[kColSynced] as num).toInt();
      final updatedAt = (existing.first[kColUpdatedAt] as num).toInt();
      if (synced == pending) return false;
      if (synced == clean && updatedAt >= remoteUpdatedAt) return false;
    }

    await _db.insert(
      tablePlans,
      withSyncMeta(plan.toMap(), updatedAt: remoteUpdatedAt)
        ..[kColSynced] = clean,
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    return true;
  }

  /// Gộp một khóa cài đặt từ cloud.
  Future<bool> mergeRemoteSetting(
    String userId,
    TimedWorkoutKv remoteItem,
  ) async {
    await _ensureReady();
    final existing = await _db.query(
      tableKv,
      columns: [kColSynced, kColUpdatedAt],
      where: '$kColUserId = ? AND k = ?',
      whereArgs: [userId, remoteItem.key],
      limit: 1,
    );
    if (existing.isNotEmpty) {
      final synced = (existing.first[kColSynced] as num).toInt();
      final updatedAt = (existing.first[kColUpdatedAt] as num).toInt();
      if (synced == pending) return false;
      if (synced == clean && updatedAt >= remoteItem.updatedAt) return false;
    }

    await _db.insert(
      tableKv,
      withSyncMeta(
        {kColUserId: userId, 'k': remoteItem.key, 'v': remoteItem.value},
        updatedAt: remoteItem.updatedAt,
      )..[kColSynced] = clean,
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    return true;
  }

  Future<int> deleteSyncedLogsMissingFrom(
    String userId,
    Set<String> remoteIds,
  ) async {
    await _ensureReady();
    final rows = await _db.query(
      tableLogs,
      columns: [kColId],
      where: '$kColUserId = ? AND $kColSynced = ?',
      whereArgs: [userId, clean],
    );
    var removed = 0;
    for (final row in rows) {
      final id = row[kColId] as String;
      if (remoteIds.contains(id)) continue;
      removed +=
          await _db.delete(tableLogs, where: '$kColId = ?', whereArgs: [id]);
    }
    return removed;
  }

  Future<int> deleteSyncedPlansMissingFrom(
    String userId,
    Set<String> remoteIds,
  ) async {
    await _ensureReady();
    final rows = await _db.query(
      tablePlans,
      columns: [kColId],
      where: '$kColUserId = ? AND $kColSynced = ?',
      whereArgs: [userId, clean],
    );
    var removed = 0;
    for (final row in rows) {
      final id = row[kColId] as String;
      if (remoteIds.contains(id)) continue;
      removed +=
          await _db.delete(tablePlans, where: '$kColId = ?', whereArgs: [id]);
    }
    return removed;
  }

  Future<int> deleteUntouchedLogSeeds(String userId) async {
    await _ensureReady();
    return _db.delete(
      tableLogs,
      where: '$kColUserId = ? AND $kColSynced = ?',
      whereArgs: [userId, seed],
    );
  }
}
