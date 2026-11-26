import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../models/workout.dart';
import '../services/firebase_bootstrap.dart';

/// Nhật ký tập luyện kèm thời điểm sửa gần nhất (`updated_at`, epoch ms).
class TimedWorkoutLog {
  const TimedWorkoutLog(this.log, this.updatedAt);

  final WorkoutLog log;
  final int updatedAt;
}

/// Chương trình tập tự tạo kèm `updated_at` (epoch ms).
class TimedWorkoutPlan {
  const TimedWorkoutPlan(this.plan, this.updatedAt);

  final CustomWorkoutPlan plan;
  final int updatedAt;
}

/// Cặp cài đặt mục tiêu tập luyện kèm `updated_at` (epoch ms).
class TimedWorkoutKv {
  const TimedWorkoutKv(this.key, this.value, this.updatedAt);

  final String key;
  final String value;
  final int updatedAt;
}

/// Nguồn dữ liệu từ xa của module Tập luyện.
///
/// Tách thành interface để `SyncedWorkoutStore` kiểm thử độc lập mà không cần
/// Firebase thật.
abstract class WorkoutRemote {
  bool get isAvailable;

  Future<void> upsertLogs(List<TimedWorkoutLog> items);

  Future<void> deleteLogs(List<String> ids);

  Future<List<TimedWorkoutLog>> fetchAllLogs();

  Future<void> upsertPlans(List<TimedWorkoutPlan> items);

  Future<void> deletePlans(List<String> ids);

  Future<List<TimedWorkoutPlan>> fetchAllPlans();

  Future<void> upsertSettings(List<TimedWorkoutKv> items);

  Future<List<TimedWorkoutKv>> fetchAllSettings();
}

/// Cài đặt bằng Cloud Firestore dưới `users/{uid}/...`:
/// * `workout_logs/{logId}`
/// * `custom_workout_plans/{planId}`
/// * `workout_kv/{key}`
class FirestoreWorkoutRemote implements WorkoutRemote {
  static const String logsCollection = 'workout_logs';
  static const String plansCollection = 'custom_workout_plans';
  static const String kvCollection = 'workout_kv';

  static const int _batchLimit = 400;

  DocumentReference<Map<String, dynamic>>? _userDoc() {
    final firestore = FirebaseBootstrap.firestore;
    final uid = FirebaseBootstrap.auth?.currentUser?.uid;
    if (firestore == null || uid == null) return null;
    return firestore.collection('users').doc(uid);
  }

  @override
  bool get isAvailable => _userDoc() != null;

  @override
  Future<void> upsertLogs(List<TimedWorkoutLog> items) async {
    final doc = _userDoc();
    if (doc == null || items.isEmpty) return;
    final col = doc.collection(logsCollection);
    for (var i = 0; i < items.length; i += _batchLimit) {
      final end =
          i + _batchLimit > items.length ? items.length : i + _batchLimit;
      final batch = col.firestore.batch();
      for (final item in items.sublist(i, end)) {
        batch.set(
          col.doc(item.log.id),
          {...item.log.toMap(), 'updated_at': item.updatedAt},
          SetOptions(merge: true),
        );
      }
      await batch.commit();
    }
  }

  @override
  Future<void> deleteLogs(List<String> ids) async {
    final doc = _userDoc();
    if (doc == null || ids.isEmpty) return;
    final col = doc.collection(logsCollection);
    for (var i = 0; i < ids.length; i += _batchLimit) {
      final end = i + _batchLimit > ids.length ? ids.length : i + _batchLimit;
      final batch = col.firestore.batch();
      for (final id in ids.sublist(i, end)) {
        batch.delete(col.doc(id));
      }
      await batch.commit();
    }
  }

  @override
  Future<List<TimedWorkoutLog>> fetchAllLogs() async {
    final doc = _userDoc();
    if (doc == null) return const [];
    final snap = await doc
        .collection(logsCollection)
        .get(const GetOptions(source: Source.server));
    final result = <TimedWorkoutLog>[];
    for (final d in snap.docs) {
      try {
        final data = <String, Object?>{...d.data(), 'id': d.id};
        final log = WorkoutLog.fromMap(data);
        final updatedAt = (data['updated_at'] as num?)?.toInt() ??
            log.completedAt.millisecondsSinceEpoch;
        result.add(TimedWorkoutLog(log, updatedAt));
      } catch (e) {
        debugPrint('FirestoreWorkoutRemote: bỏ qua log ${d.id}: $e');
      }
    }
    return result;
  }

  @override
  Future<void> upsertPlans(List<TimedWorkoutPlan> items) async {
    final doc = _userDoc();
    if (doc == null || items.isEmpty) return;
    final col = doc.collection(plansCollection);
    for (var i = 0; i < items.length; i += _batchLimit) {
      final end =
          i + _batchLimit > items.length ? items.length : i + _batchLimit;
      final batch = col.firestore.batch();
      for (final item in items.sublist(i, end)) {
        batch.set(
          col.doc(item.plan.id),
          {...item.plan.toMap(), 'updated_at': item.updatedAt},
          SetOptions(merge: true),
        );
      }
      await batch.commit();
    }
  }

  @override
  Future<void> deletePlans(List<String> ids) async {
    final doc = _userDoc();
    if (doc == null || ids.isEmpty) return;
    final col = doc.collection(plansCollection);
    for (var i = 0; i < ids.length; i += _batchLimit) {
      final end = i + _batchLimit > ids.length ? ids.length : i + _batchLimit;
      final batch = col.firestore.batch();
      for (final id in ids.sublist(i, end)) {
        batch.delete(col.doc(id));
      }
      await batch.commit();
    }
  }

  @override
  Future<List<TimedWorkoutPlan>> fetchAllPlans() async {
    final doc = _userDoc();
    if (doc == null) return const [];
    final snap = await doc
        .collection(plansCollection)
        .get(const GetOptions(source: Source.server));
    final result = <TimedWorkoutPlan>[];
    for (final d in snap.docs) {
      try {
        final data = <String, Object?>{...d.data(), 'id': d.id};
        final plan = CustomWorkoutPlan.fromMap(data);
        final updatedAt = (data['updated_at'] as num?)?.toInt() ??
            plan.createdAt.millisecondsSinceEpoch;
        result.add(TimedWorkoutPlan(plan, updatedAt));
      } catch (e) {
        debugPrint('FirestoreWorkoutRemote: bỏ qua plan ${d.id}: $e');
      }
    }
    return result;
  }

  @override
  Future<void> upsertSettings(List<TimedWorkoutKv> items) async {
    final doc = _userDoc();
    if (doc == null || items.isEmpty) return;
    final col = doc.collection(kvCollection);
    final batch = col.firestore.batch();
    for (final item in items) {
      batch.set(
        col.doc(item.key),
        {'v': item.value, 'updated_at': item.updatedAt},
        SetOptions(merge: true),
      );
    }
    await batch.commit();
  }

  @override
  Future<List<TimedWorkoutKv>> fetchAllSettings() async {
    final doc = _userDoc();
    if (doc == null) return const [];
    final snap = await doc
        .collection(kvCollection)
        .get(const GetOptions(source: Source.server));
    final result = <TimedWorkoutKv>[];
    for (final d in snap.docs) {
      final data = d.data();
      final val = data['v']?.toString();
      if (val == null) continue;
      final updatedAt = (data['updated_at'] as num?)?.toInt() ?? 0;
      result.add(TimedWorkoutKv(d.id, val, updatedAt));
    }
    return result;
  }
}
