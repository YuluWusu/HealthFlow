import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';

import '../data/account_store.dart';
import '../data/app_settings_store.dart';
import '../data/db/app_database.dart';
import '../data/db/db_conventions.dart';
import '../data/db/tables/core_tables.dart';
import '../data/health_repository.dart';
import '../data/nutrition_repository.dart';
import '../data/workout_repository.dart';
import '../models/health_metric.dart';
import '../models/nutrition.dart';
import '../models/user.dart';
import '../models/workout.dart';
import 'firebase_bootstrap.dart';

/// Một dòng nhật ký sao lưu / khôi phục dữ liệu.
class SyncLogEntry {
  const SyncLogEntry({
    required this.id,
    required this.userId,
    required this.action,
    required this.status,
    required this.itemCount,
    required this.message,
    required this.createdAt,
  });

  final String id;
  final String userId;

  /// `'backup'` hoặc `'restore'`.
  final String action;

  /// `'cloud_ok'`, `'local_only'`, `'error'`.
  final String status;
  final int itemCount;
  final String message;
  final DateTime createdAt;

  bool get isCloud => status == 'cloud_ok';

  factory SyncLogEntry.fromMap(Map<String, Object?> map) {
    return SyncLogEntry(
      id: map['id'] as String,
      userId: map['user_id'] as String,
      action: map['action'] as String? ?? 'backup',
      status: map['status'] as String? ?? 'local_only',
      itemCount: (map['item_count'] as num?)?.toInt() ?? 0,
      message: map['message'] as String? ?? '',
      createdAt: DateTime.fromMillisecondsSinceEpoch(
        (map['created_at'] as num?)?.toInt() ?? 0,
      ),
    );
  }
}

/// Kết quả trả về sau khi chạy đồng bộ / khôi phục.
class SyncResult {
  const SyncResult({
    required this.success,
    required this.cloudSynced,
    required this.itemCount,
    required this.message,
    required this.timestamp,
  });

  final bool success;
  final bool cloudSynced;
  final int itemCount;
  final String message;
  final DateTime timestamp;
}

/// Dịch vụ đồng bộ dữ liệu dùng chung cho cả 4 module giữa SQLite và
/// Cloud Firestore (`users/{uid}/...`).
class SyncService extends ChangeNotifier {
  SyncService({
    Database? database,
    AppSettingsStore? settingsStore,
  })  : _overrideDb = database,
        _settingsStore = settingsStore ?? AppSettingsStore.instance;

  static final SyncService instance = SyncService();

  final Database? _overrideDb;
  final AppSettingsStore _settingsStore;

  bool _isSyncing = false;
  DateTime? _lastSyncedAt;
  String? _lastMessage;
  bool _lastCloudConnected = false;

  bool get isSyncing => _isSyncing;
  DateTime? get lastSyncedAt => _lastSyncedAt;
  String? get lastMessage => _lastMessage;
  bool get isCloudAvailable => FirebaseBootstrap.isAvailable;
  bool get isCloudSessionActive =>
      FirebaseBootstrap.isAvailable &&
      FirebaseBootstrap.auth?.currentUser != null;
  bool get lastCloudConnected => _lastCloudConnected;

  Future<Database?> _resolveDb() async {
    if (_overrideDb != null && _overrideDb.isOpen) return _overrideDb;
    if (AppDatabase.instance.isOpen) return AppDatabase.instance.database;
    return null;
  }

  /// Đẩy hồ sơ người dùng lên Firestore `users/{uid}` (không gửi mật khẩu).
  Future<bool> pushUserProfile(User user) async {
    final db = await _resolveDb();
    final firestore = FirebaseBootstrap.firestore;
    final fbUser = FirebaseBootstrap.auth?.currentUser;
    if (firestore == null || fbUser == null) return false;

    try {
      await firestore
          .collection('users')
          .doc(fbUser.uid)
          .set(user.toFirestoreMap(), SetOptions(merge: true));

      if (db != null) {
        await db.update(
          CoreTables.tableUsers,
          {kColSynced: 1},
          where: 'id = ?',
          whereArgs: [user.id],
        );
      }
      return true;
    } catch (e) {
      if (kDebugMode) {
        debugPrint('SyncService.pushUserProfile error: ${e.runtimeType}');
      }
      return false;
    }
  }

  /// Kéo hồ sơ người dùng từ Firestore `users/{uid}`.
  Future<User?> pullUserProfile(
    String uid, {
    String existingPasswordHash = '',
    String? existingAvatarPath,
  }) async {
    final firestore = FirebaseBootstrap.firestore;
    if (firestore == null) return null;
    try {
      final snap = await firestore.collection('users').doc(uid).get();
      if (!snap.exists || snap.data() == null) return null;
      return User.fromFirestoreMap(
        Map<String, Object?>.from(snap.data()!),
        idOverride: snap.id,
        existingPasswordHash: existingPasswordHash,
        existingAvatarPath: existingAvatarPath,
      );
    } catch (e) {
      if (kDebugMode) {
        debugPrint('SyncService.pullUserProfile error: ${e.runtimeType}');
      }
      return null;
    }
  }

  /// API dùng chung cho 3 thành viên (Sức khỏe, Tập luyện, Dinh dưỡng):
  /// Đẩy 1 bản ghi bất kỳ lên `users/{userId}/{collection}/{docId}`.
  Future<bool> pushRecord({
    required String userId,
    required String collection,
    required String docId,
    required Map<String, Object?> data,
    String? sqliteTable,
  }) async {
    final firestore = FirebaseBootstrap.firestore;
    final fbUser = FirebaseBootstrap.auth?.currentUser;
    if (firestore == null || fbUser == null) {
      return false;
    }
    try {
      final payload = stripSyncMeta({
        ...data,
        'updated_at': nowEpochMs(),
      });
      await firestore
          .collection('users')
          .doc(fbUser.uid)
          .collection(collection)
          .doc(docId)
          .set(payload, SetOptions(merge: true));

      if (sqliteTable != null) {
        final db = await _resolveDb();
        if (db != null) {
          await db.update(
            sqliteTable,
            {kColSynced: 1},
            where: 'id = ?',
            whereArgs: [docId],
          );
        }
      }
      return true;
    } catch (e) {
      if (kDebugMode) {
        debugPrint('SyncService.pushRecord error ($collection): ${e.runtimeType}');
      }
      return false;
    }
  }

  /// Xóa 1 bản ghi khỏi `users/{userId}/{collection}/{docId}`.
  Future<bool> deleteRecord({
    required String userId,
    required String collection,
    required String docId,
  }) async {
    final firestore = FirebaseBootstrap.firestore;
    final fbUser = FirebaseBootstrap.auth?.currentUser;
    if (firestore == null || fbUser == null) {
      return false;
    }
    try {
      await firestore
          .collection('users')
          .doc(fbUser.uid)
          .collection(collection)
          .doc(docId)
          .delete();
      return true;
    } catch (e) {
      if (kDebugMode) {
        debugPrint('SyncService.deleteRecord error ($collection): ${e.runtimeType}');
      }
      return false;
    }
  }

  /// API dùng chung cho 3 thành viên:
  /// Kéo toàn bộ collection của một người dùng từ Firestore.
  Future<List<Map<String, Object?>>> pullCollection({
    required String userId,
    required String collection,
  }) async {
    final firestore = FirebaseBootstrap.firestore;
    final fbUser = FirebaseBootstrap.auth?.currentUser;
    if (firestore == null || fbUser == null) {
      return const [];
    }
    try {
      final snap = await firestore
          .collection('users')
          .doc(fbUser.uid)
          .collection(collection)
          .get();
      return snap.docs
          .map((d) => <String, Object?>{'id': d.id, ...d.data()})
          .toList();
    } catch (e) {
      if (kDebugMode) {
        debugPrint('SyncService.pullCollection error ($collection): ${e.runtimeType}');
      }
      return const [];
    }
  }

  /// Sao lưu toàn bộ dữ liệu hiện tại của [user] (Hồ sơ, Cài đặt, Chỉ số sức khỏe,
  /// Tập luyện, Dinh dưỡng) xuống SQLite và đẩy lên Cloud Firestore nếu khả dụng.
  Future<SyncResult> syncAllForUser(
    User user, {
    AccountStore? accountStore,
    HealthRepository? health,
    WorkoutRepository? workout,
    NutritionRepository? nutrition,
  }) async {
    _isSyncing = true;
    notifyListeners();

    final now = DateTime.now();
    try {
      // 1. Đảm bảo hồ sơ được lưu chắc chắn trong SQLite.
      if (accountStore != null) {
        await accountStore.update(user);
      }

      final settingsMap = await _settingsStore.getAllForUser(user.id);
      final healthList = health?.metrics ?? const <HealthMetric>[];
      final workoutList = workout != null
          ? (workout.allLogs.isNotEmpty ? workout.allLogs : workout.todayLogs)
          : const <WorkoutLog>[];
      final customPlansCount = workout?.customPlans.length ?? 0;
      final mealList = nutrition?.todayEntries ?? const <MealEntry>[];
      final totalItems = 1 +
          settingsMap.length +
          healthList.length +
          workoutList.length +
          customPlansCount +
          mealList.length;

      final firestore = FirebaseBootstrap.firestore;
      final fbUser = FirebaseBootstrap.auth?.currentUser;

      if (firestore != null && fbUser != null) {
        final uid = fbUser.uid;
        final userDoc = firestore.collection('users').doc(uid);

        await userDoc.set(user.toFirestoreMap(), SetOptions(merge: true));

        if (settingsMap.isNotEmpty) {
          await userDoc.collection('meta').doc('settings').set({
            'values': settingsMap,
            'updated_at': nowEpochMs(),
          }, SetOptions(merge: true));
        }

        // Đẩy dữ liệu từ 3 module bằng WriteBatch (giới hạn 400 mỗi batch).
        final batch = firestore.batch();
        var batchOps = 0;

        // Chỉ số sức khỏe đi qua SyncedHealthStore (có updated_at thật, đồng bộ
        // cả thao tác xóa) thay vì ghi trực tiếp ở đây.
        if (health != null) {
          await health.syncNow(user.id, heightCm: user.heightCm);
        }
        if (workout != null) {
          final pushedViaSyncedStore = await workout.syncNow(user.id);
          if (!pushedViaSyncedStore) {
            for (final w in workoutList.take(100)) {
              batch.set(
                userDoc.collection('workout_logs').doc(w.id),
                {...w.toMap(), 'updated_at': nowEpochMs()},
                SetOptions(merge: true),
              );
              batchOps++;
            }
          }
        }
        if (nutrition != null) {
          // Đẩy đầy đủ hàng đợi offline của Dinh dưỡng (bữa ăn ngày cũ, combo,
          // nước uống, nutrition_kv, food_items của user và tombstones).
          final pushedPending = await nutrition.syncPending(user.id);
          if (pushedPending == 0) {
            for (final meal in mealList.take(150)) {
              batch.set(
                userDoc.collection('meal_entries').doc(meal.id),
                {...meal.toCloudMap(), 'updated_at': nowEpochMs()},
                SetOptions(merge: true),
              );
              batchOps++;
            }
          }
        }

        if (batchOps > 0) {
          await batch.commit();
        }

        await _settingsStore.markAllSynced(user.id);
        final db = await _resolveDb();
        if (db != null) {
          await db.update(
            CoreTables.tableUsers,
            {kColSynced: 1},
            where: 'id = ?',
            whereArgs: [user.id],
          );
        }

        final msg = 'Đã đồng bộ $totalItems mục dữ liệu thành công.';
        await _recordSyncLog(
          userId: user.id,
          action: 'backup',
          status: 'cloud_ok',
          itemCount: totalItems,
          message: msg,
        );

        _lastSyncedAt = now;
        _lastMessage = msg;
        _lastCloudConnected = true;

        return SyncResult(
          success: true,
          cloudSynced: true,
          itemCount: totalItems,
          message: msg,
          timestamp: now,
        );
      }

      // Chế độ lưu trên thiết bị khi tài khoản chưa bật đồng bộ đám mây.
      final msg = 'Đã sao lưu $totalItems mục dữ liệu an toàn trên thiết bị.';
      await _recordSyncLog(
        userId: user.id,
        action: 'backup',
        status: 'local_only',
        itemCount: totalItems,
        message: msg,
      );

      _lastSyncedAt = now;
      _lastMessage = msg;
      _lastCloudConnected = false;

      return SyncResult(
        success: true,
        cloudSynced: false,
        itemCount: totalItems,
        message: msg,
        timestamp: now,
      );
    } catch (e) {
      final msg = 'Không thể đồng bộ lúc này. Vui lòng kiểm tra kết nối mạng.';
      await _recordSyncLog(
        userId: user.id,
        action: 'backup',
        status: 'error',
        itemCount: 0,
        message: msg,
      );
      _lastMessage = msg;
      return SyncResult(
        success: false,
        cloudSynced: false,
        itemCount: 0,
        message: msg,
        timestamp: now,
      );
    } finally {
      _isSyncing = false;
      notifyListeners();
    }
  }

  /// Khôi phục dữ liệu từ Cloud Firestore về máy khi đăng nhập thiết bị mới.
  Future<SyncResult> restoreForUser(
    User user, {
    HealthRepository? health,
    WorkoutRepository? workout,
    NutritionRepository? nutrition,
  }) async {
    _isSyncing = true;
    notifyListeners();

    final now = DateTime.now();
    try {
      final firestore = FirebaseBootstrap.firestore;
      final fbUser = FirebaseBootstrap.auth?.currentUser;
      if (firestore == null || fbUser == null) {
        const msg =
            'Tài khoản chưa bật đồng bộ đám mây. Dữ liệu hiện được lưu trực tiếp trên thiết bị.';
        await _recordSyncLog(
          userId: user.id,
          action: 'restore',
          status: 'local_only',
          itemCount: 0,
          message: msg,
        );
        return SyncResult(
          success: false,
          cloudSynced: false,
          itemCount: 0,
          message: msg,
          timestamp: now,
        );
      }

      final uid = fbUser.uid;
      final userDoc = firestore.collection('users').doc(uid);
      var restoredCount = 0;

      // 1. Cài đặt
      final settingsSnap =
          await userDoc.collection('meta').doc('settings').get();
      if (settingsSnap.exists) {
        final rawValues = settingsSnap.data()?['values'];
        if (rawValues is Map) {
          final parsed = <String, String>{
            for (final e in rawValues.entries) e.key.toString(): e.value.toString(),
          };
          await _settingsStore.applyMap(parsed, userId: user.id);
          restoredCount += parsed.length;
        }
      }

      // 2. Chỉ số sức khỏe: gộp hai chiều, bản mới hơn thắng.
      if (health != null) {
        restoredCount +=
            await health.restoreFromCloud(user.id, heightCm: user.heightCm);
      }

      // 3. Nhật ký & chương trình tập luyện: gộp hai chiều qua SyncedWorkoutStore.
      if (workout != null) {
        final merged = await workout.restoreFromCloud(user.id);
        if (merged > 0) {
          restoredCount += merged;
        } else {
          final rows =
              await pullCollection(userId: uid, collection: 'workout_logs');
          restoredCount += rows.length;
          await workout.loadDay(user.id);
        }
      }

      // 4. Nhật ký ăn uống
      if (nutrition != null) {
        await nutrition.restoreFromCloud(user.id, force: true);
        await nutrition.loadDay(
          userId: user.id,
          calorieGoal: user.dailyCalorieGoal,
        );
      }

      final msg = restoredCount > 0
          ? 'Đã khôi phục $restoredCount mục dữ liệu về thiết bị.'
          : 'Dữ liệu của bạn đã được cập nhật mới nhất.';

      await _recordSyncLog(
        userId: user.id,
        action: 'restore',
        status: 'cloud_ok',
        itemCount: restoredCount,
        message: msg,
      );

      _lastSyncedAt = now;
      _lastMessage = msg;
      _lastCloudConnected = true;

      return SyncResult(
        success: true,
        cloudSynced: true,
        itemCount: restoredCount,
        message: msg,
        timestamp: now,
      );
    } catch (e) {
      final msg = 'Khôi phục thất bại: $e';
      await _recordSyncLog(
        userId: user.id,
        action: 'restore',
        status: 'error',
        itemCount: 0,
        message: msg,
      );
      return SyncResult(
        success: false,
        cloudSynced: false,
        itemCount: 0,
        message: msg,
        timestamp: now,
      );
    } finally {
      _isSyncing = false;
      notifyListeners();
    }
  }

  /// Xóa toàn bộ dữ liệu subcollection của [uid] trên Cloud Firestore theo batch
  /// trước khi xóa tài khoản (xử lý an toàn nếu thiết bị đang ngoại tuyến).
  Future<void> purgeCloudUserData(String uid) async {
    final firestore = FirebaseBootstrap.firestore;
    if (firestore == null || uid.trim().isEmpty) return;

    const subcollections = [
      'health_metrics',
      'workout_logs',
      'custom_workout_plans',
      'workout_kv',
      'food_items',
      'meal_entries',
      'meal_combos',
      'water_logs',
      'nutrition_kv',
      'meta',
    ];

    final userDoc = firestore.collection('users').doc(uid);
    for (final col in subcollections) {
      try {
        while (true) {
          final snap = await userDoc.collection(col).limit(400).get();
          if (snap.docs.isEmpty) break;
          final batch = firestore.batch();
          for (final doc in snap.docs) {
            batch.delete(doc.reference);
          }
          await batch.commit();
          if (snap.docs.length < 400) break;
        }
      } catch (e) {
        if (kDebugMode) {
          debugPrint('SyncService.purgeCloudUserData ($col): ${e.runtimeType}');
        }
      }
    }
  }

  /// Đọc lịch sử đồng bộ lưu trong SQLite `sync_logs`.
  Future<List<SyncLogEntry>> recentLogs(
    String userId, {
    int limit = 15,
  }) async {
    final db = await _resolveDb();
    if (db == null) return const [];
    final rows = await db.query(
      CoreTables.tableSyncLogs,
      where: 'user_id = ?',
      whereArgs: [userId],
      orderBy: 'created_at DESC',
      limit: limit,
    );
    return rows.map(SyncLogEntry.fromMap).toList();
  }

  /// Lấy lần đồng bộ gần nhất trong SQLite.
  Future<SyncLogEntry?> lastSyncForUser(String userId) async {
    final logs = await recentLogs(userId, limit: 1);
    return logs.isEmpty ? null : logs.first;
  }

  Future<void> _recordSyncLog({
    required String userId,
    required String action,
    required String status,
    required int itemCount,
    required String message,
  }) async {
    final db = await _resolveDb();
    if (db == null) return;
    final id = 'sync-${DateTime.now().microsecondsSinceEpoch}';
    await db.insert(CoreTables.tableSyncLogs, {
      'id': id,
      'user_id': userId,
      'action': action,
      'status': status,
      'item_count': itemCount,
      'message': message,
      'created_at': nowEpochMs(),
    });
  }
}
