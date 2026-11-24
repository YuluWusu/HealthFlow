import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../models/health_metric.dart';
import '../services/firebase_bootstrap.dart';

/// Một chỉ số kèm thời điểm sửa gần nhất (`updated_at`, epoch ms), dùng để
/// so sánh bản nào mới hơn khi đồng bộ hai chiều.
class TimedMetric {
  const TimedMetric(this.metric, this.updatedAt);

  final HealthMetric metric;
  final int updatedAt;
}

/// Nguồn dữ liệu từ xa của module Sức khỏe.
///
/// Tách thành interface để [SyncedHealthStore] kiểm thử được mà không cần
/// Firebase thật.
abstract class HealthRemote {
  /// `true` khi Firebase đã khởi tạo và người dùng đã đăng nhập Firebase Auth.
  bool get isAvailable;

  /// Ghi (tạo hoặc gộp) các chỉ số lên cloud.
  Future<void> upsertAll(List<TimedMetric> items);

  /// Xóa các chỉ số theo id trên cloud.
  Future<void> deleteAll(List<String> ids);

  /// Lấy toàn bộ chỉ số của tài khoản trực tiếp từ máy chủ.
  Future<List<TimedMetric>> fetchAll();
}

/// Cài đặt bằng Cloud Firestore: `users/{uid}/health_metrics/{metricId}`.
class FirestoreHealthRemote implements HealthRemote {
  static const String collectionName = 'health_metrics';

  /// Firestore giới hạn 500 thao tác mỗi batch.
  static const int _batchLimit = 400;

  CollectionReference<Map<String, dynamic>>? _collection() {
    final firestore = FirebaseBootstrap.firestore;
    final uid = FirebaseBootstrap.auth?.currentUser?.uid;
    if (firestore == null || uid == null) return null;
    return firestore.collection('users').doc(uid).collection(collectionName);
  }

  @override
  bool get isAvailable => _collection() != null;

  @override
  Future<void> upsertAll(List<TimedMetric> items) async {
    final col = _collection();
    if (col == null || items.isEmpty) return;
    for (var i = 0; i < items.length; i += _batchLimit) {
      final end =
          i + _batchLimit > items.length ? items.length : i + _batchLimit;
      final batch = col.firestore.batch();
      for (final item in items.sublist(i, end)) {
        batch.set(
          col.doc(item.metric.id),
          {...item.metric.toMap(), 'updated_at': item.updatedAt},
          SetOptions(merge: true),
        );
      }
      await batch.commit();
    }
  }

  @override
  Future<void> deleteAll(List<String> ids) async {
    final col = _collection();
    if (col == null || ids.isEmpty) return;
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
  Future<List<TimedMetric>> fetchAll() async {
    final col = _collection();
    if (col == null) return const [];
    // Source.server: khi mất mạng thì báo lỗi thay vì trả bản cache thiếu,
    // tránh việc hiểu nhầm "không có trên cloud" thành "đã bị xóa".
    final snap = await col.get(const GetOptions(source: Source.server));
    final result = <TimedMetric>[];
    for (final doc in snap.docs) {
      try {
        final data = <String, Object?>{...doc.data(), 'id': doc.id};
        final metric = HealthMetric.fromMap(data);
        final updatedAt =
            (data['updated_at'] as num?)?.toInt() ??
                metric.recordedAt.millisecondsSinceEpoch;
        result.add(TimedMetric(metric, updatedAt));
      } catch (e) {
        debugPrint('FirestoreHealthRemote: bỏ qua tài liệu ${doc.id}: $e');
      }
    }
    return result;
  }
}