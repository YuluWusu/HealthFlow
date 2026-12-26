import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/health_metric.dart';
import 'health_remote.dart';
import 'health_store.dart';
import 'sqflite_health_store.dart';

/// [HealthStore] ghi vào SQLite trước (luôn thành công, dùng được offline)
/// rồi tự đồng bộ lên Firestore ở nền.
///
/// * Thêm / sửa / xóa: ghi SQLite ngay, sau đó tự gọi [syncUp] mà không chờ.
/// * Offline hoặc lỗi: thay đổi giữ trạng thái "chưa đồng bộ" và được đẩy ở lần
///   [syncUp] kế tiếp (mở lại app, đăng nhập, ghi thêm dữ liệu...).
/// * [syncDown]: gộp dữ liệu từ thiết bị khác, bản sửa mới hơn thắng.
class SyncedHealthStore implements HealthStore, HealthSyncable {
  SyncedHealthStore({
    required SqfliteHealthStore local,
    required HealthRemote remote,
    this.timeout = const Duration(seconds: 12),
  })  // Tham số có tên không thể bắt đầu bằng "_", nên gán qua initializer list.
      // ignore: prefer_initializing_formals
      : _local = local,
        // ignore: prefer_initializing_formals
        _remote = remote;

  final SqfliteHealthStore _local;
  final HealthRemote _remote;

  /// Thời gian chờ tối đa cho một lần gọi mạng. Firestore khi mất mạng sẽ treo
  /// thao tác ghi cho tới khi có mạng lại, nên cần giới hạn để không chặn hàng
  /// đợi đồng bộ.
  final Duration timeout;

  /// Hàng đợi tuần tự: syncUp và syncDown không bao giờ chạy chồng lên nhau,
  /// nếu không một bản ghi vừa đẩy xong có thể bị hiểu nhầm là "đã bị xóa trên
  /// cloud" khi syncDown so sánh với ảnh chụp cũ.
  Future<void> _tail = Future<void>.value();

  Future<T> _locked<T>(Future<T> Function() task) {
    final result = _tail.then((_) => task());
    _tail = result.then((_) {}, onError: (_) {});
    return result;
  }

  /// Lần đẩy đang xếp hàng, chưa bắt đầu chạy, của [_queuedUser]. Nhiều thay
  /// đổi liên tiếp dùng chung một lần đẩy thay vì xếp hàng từng lần.
  Future<bool>? _queuedPush;
  String? _queuedUser;

  // --- HealthStore: ghi cục bộ rồi đồng bộ nền -----------------------------

  @override
  Future<List<HealthMetric>> byUser(String userId) => _local.byUser(userId);

  @override
  Future<void> insert(HealthMetric metric) async {
    await _local.insert(metric);
    unawaited(syncUp(metric.userId));
  }

  @override
  Future<void> update(HealthMetric metric) async {
    await _local.update(metric);
    unawaited(syncUp(metric.userId));
  }

  @override
  Future<void> delete(String id) async {
    final userId = await _local.userIdOf(id);
    await _local.delete(id);
    if (userId != null) unawaited(syncUp(userId));
  }

  @override
  Future<void> seedIfEmpty(String userId) => _local.seedIfEmpty(userId);

  // --- HealthSyncable ------------------------------------------------------

  @override
  bool get canSync => _remote.isAvailable;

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
    if (!_remote.isAvailable) return false;
    try {
      // 1. Thêm / sửa. BMI là chỉ số tính lại nên không đẩy, chỉ đánh dấu xong.
      final unsynced = await _local.unsyncedWithTime(userId);
      final toPush = [
        for (final item in unsynced)
          if (!item.metric.type.isDerived) item,
      ];
      if (toPush.isNotEmpty) {
        await _remote.upsertAll(toPush).timeout(timeout);
      }
      if (unsynced.isNotEmpty) await _local.markSynced(unsynced);

      // 2. Xóa.
      final deletions = await _local.pendingDeletes(userId);
      if (deletions.isNotEmpty) {
        await _remote.deleteAll(deletions).timeout(timeout);
        await _local.clearPendingDeletes(deletions);
      }
      return true;
    } catch (e) {
      debugPrint('SyncedHealthStore.syncUp thất bại, sẽ thử lại sau: $e');
      return false;
    }
  }

  @override
  Future<int> syncDown(String userId) => _locked(() => _pullOnce(userId));

  Future<int> _pullOnce(String userId) async {
    if (!_remote.isAvailable) return 0;
    try {
      final remoteItems = await _remote.fetchAll().timeout(timeout);

      // Chỉ số kéo về luôn gắn với người dùng cục bộ hiện tại, vì id người
      // dùng trong tài liệu có thể khác giữa các thiết bị.
      var changed = 0;
      final remoteIds = <String>{};
      var hasRealData = false;
      for (final item in remoteItems) {
        final m = item.metric;
        if (m.type.isDerived) continue;
        remoteIds.add(m.id);
        if (!m.id.startsWith('seed-')) hasRealData = true;
      }

      // Xóa số liệu mẫu trước khi gộp để dữ liệu thật không lẫn với dữ liệu mẫu.
      if (hasRealData) changed += await _local.deleteUntouchedSeeds(userId);

      for (final item in remoteItems) {
        final m = item.metric;
        if (m.type.isDerived) continue;
        final mine = HealthMetric(
          id: m.id,
          userId: userId,
          type: m.type,
          value: m.value,
          valueSecondary: m.valueSecondary,
          recordedAt: m.recordedAt,
          note: m.note,
          source: m.source,
        );
        if (await _local.mergeRemote(mine, item.updatedAt)) changed++;
      }

      // Chỉ số đã bị xóa ở thiết bị khác.
      changed += await _local.deleteSyncedMissingFrom(userId, remoteIds);
      return changed;
    } catch (e) {
      debugPrint('SyncedHealthStore.syncDown thất bại: $e');
      return 0;
    }
  }
}