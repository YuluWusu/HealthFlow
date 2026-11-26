import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/workout.dart';
import 'sqflite_workout_store.dart';
import 'workout_remote.dart';
import 'workout_store.dart';

/// [WorkoutStore] ghi xuống SQLite trước (offline-first, phản hồi tức thì) rồi
/// tự đồng bộ hai chiều với Cloud Firestore ở nền.
class SyncedWorkoutStore implements WorkoutStore, WorkoutSyncable {
  SyncedWorkoutStore({
    required this.local,
    required this.remote,
    this.timeout = const Duration(seconds: 12),
  });

  final SqfliteWorkoutStore local;
  final WorkoutRemote remote;
  final Duration timeout;

  Future<void> _tail = Future<void>.value();

  Future<T> _locked<T>(Future<T> Function() task) {
    final result = _tail.then((_) => task());
    _tail = result.then((_) {}, onError: (_) {});
    return result;
  }

  Future<bool>? _queuedPush;
  String? _queuedUser;

  // ── WorkoutStore: ghi cục bộ rồi tự đẩy nền ────────────────────────────────

  @override
  Future<List<Workout>> catalog() => local.catalog();

  @override
  Future<Workout?> findWorkout(String workoutId) =>
      local.findWorkout(workoutId);

  @override
  Future<List<WorkoutLog>> logsByDay(String userId, DateTime day) =>
      local.logsByDay(userId, day);

  @override
  Future<List<WorkoutLog>> logsByUser(String userId) =>
      local.logsByUser(userId);

  @override
  Future<List<WorkoutLog>> logsInRange(
    String userId,
    DateTime from,
    DateTime to,
  ) =>
      local.logsInRange(userId, from, to);

  @override
  Future<void> insertLog(WorkoutLog log) async {
    await local.insertLog(log);
    unawaited(syncUp(log.userId));
  }

  @override
  Future<void> updateLog(WorkoutLog log) async {
    await local.updateLog(log);
    unawaited(syncUp(log.userId));
  }

  @override
  Future<void> deleteLog(String logId) async {
    final userId = await local.userIdOfLog(logId);
    await local.deleteLog(logId);
    if (userId != null) unawaited(syncUp(userId));
  }

  @override
  Future<List<CustomWorkoutPlan>> customPlans(String userId) =>
      local.customPlans(userId);

  @override
  Future<void> saveCustomPlan(CustomWorkoutPlan plan) async {
    await local.saveCustomPlan(plan);
    unawaited(syncUp(plan.userId));
  }

  @override
  Future<void> deleteCustomPlan(String planId) async {
    final userId = await local.userIdOfPlan(planId);
    await local.deleteCustomPlan(planId);
    if (userId != null) unawaited(syncUp(userId));
  }

  @override
  Future<String?> getSetting(String userId, String key) =>
      local.getSetting(userId, key);

  @override
  Future<void> setSetting(String userId, String key, String value) async {
    await local.setSetting(userId, key, value);
    unawaited(syncUp(userId));
  }

  @override
  Future<void> seedIfEmpty(String userId) => local.seedIfEmpty(userId);

  Future<void> seedStarterPlanIfEmpty(String userId) =>
      local.seedStarterPlanIfEmpty(userId);

  // ── WorkoutSyncable ────────────────────────────────────────────────────────

  @override
  bool get canSync => remote.isAvailable;

  @override
  Future<bool> syncUp(String userId) {
    final queued = _queuedPush;
    if (queued != null && _queuedUser == userId) return queued;
    _queuedUser = userId;
    final push = _locked(() {
      _queuedPush = null;
      _queuedUser = null;
      return _pushOnce(userId);
    });
    _queuedPush = push;
    return push;
  }

  Future<bool> _pushOnce(String userId) async {
    if (!remote.isAvailable) return false;
    try {
      // 1. Nhật ký buổi tập thêm / sửa.
      final unsyncedLogs = await local.unsyncedLogsWithTime(userId);
      if (unsyncedLogs.isNotEmpty) {
        await remote.upsertLogs(unsyncedLogs).timeout(timeout);
        await local.markLogsSynced(unsyncedLogs);
      }

      // 2. Nhật ký buổi tập đã xóa.
      final deletedLogs = await local.pendingDeletes(
        userId,
        entityType: SqfliteWorkoutStore.entityLog,
      );
      if (deletedLogs.isNotEmpty) {
        await remote.deleteLogs(deletedLogs).timeout(timeout);
        await local.clearPendingDeletes(
          deletedLogs,
          entityType: SqfliteWorkoutStore.entityLog,
        );
      }

      // 3. Chương trình tập tùy chỉnh thêm / sửa.
      final unsyncedPlans = await local.unsyncedPlansWithTime(userId);
      if (unsyncedPlans.isNotEmpty) {
        await remote.upsertPlans(unsyncedPlans).timeout(timeout);
        await local.markPlansSynced(unsyncedPlans);
      }

      // 4. Chương trình tập tùy chỉnh đã xóa.
      final deletedPlans = await local.pendingDeletes(
        userId,
        entityType: SqfliteWorkoutStore.entityPlan,
      );
      if (deletedPlans.isNotEmpty) {
        await remote.deletePlans(deletedPlans).timeout(timeout);
        await local.clearPendingDeletes(
          deletedPlans,
          entityType: SqfliteWorkoutStore.entityPlan,
        );
      }

      // 5. Cài đặt mục tiêu tập luyện.
      final unsyncedKv = await local.unsyncedSettingsWithTime(userId);
      if (unsyncedKv.isNotEmpty) {
        await remote.upsertSettings(unsyncedKv).timeout(timeout);
        await local.markSettingsSynced(userId, unsyncedKv);
      }

      return true;
    } catch (e) {
      debugPrint('SyncedWorkoutStore.syncUp thất bại, sẽ thử lại sau: $e');
      return false;
    }
  }

  @override
  Future<int> syncDown(String userId) => _locked(() => _pullOnce(userId));

  Future<int> _pullOnce(String userId) async {
    if (!remote.isAvailable) return 0;
    try {
      var changed = 0;

      // 1. Kéo nhật ký buổi tập.
      final remoteLogs = await remote.fetchAllLogs().timeout(timeout);
      final remoteLogIds = <String>{};
      var hasRealLogs = false;
      for (final item in remoteLogs) {
        remoteLogIds.add(item.log.id);
        if (!item.log.id.startsWith('seed-')) hasRealLogs = true;
      }
      if (hasRealLogs) {
        changed += await local.deleteUntouchedLogSeeds(userId);
      }
      for (final item in remoteLogs) {
        final mine = item.log.copyWith(userId: userId);
        if (await local.mergeRemoteLog(mine, item.updatedAt)) changed++;
      }
      changed += await local.deleteSyncedLogsMissingFrom(userId, remoteLogIds);

      // 2. Kéo chương trình tùy chỉnh.
      final remotePlans = await remote.fetchAllPlans().timeout(timeout);
      final remotePlanIds = <String>{};
      for (final item in remotePlans) {
        remotePlanIds.add(item.plan.id);
        final mine = item.plan.copyWith(userId: userId);
        if (await local.mergeRemotePlan(mine, item.updatedAt)) changed++;
      }
      changed +=
          await local.deleteSyncedPlansMissingFrom(userId, remotePlanIds);

      // 3. Kéo cài đặt mục tiêu.
      final remoteSettings = await remote.fetchAllSettings().timeout(timeout);
      for (final kv in remoteSettings) {
        if (await local.mergeRemoteSetting(userId, kv)) changed++;
      }

      return changed;
    } catch (e) {
      debugPrint('SyncedWorkoutStore.syncDown thất bại: $e');
      return 0;
    }
  }
}
