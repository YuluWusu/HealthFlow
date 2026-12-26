import 'dart:async';

import 'package:flutter/foundation.dart';

import '../data/health_store.dart';
import '../models/health_metric.dart';

/// Truy vấn và tổng hợp chỉ số sức khỏe cho giao diện.
///
/// Repository giữ sẵn danh sách chỉ số trong bộ nhớ đệm để giao diện đọc
/// đồng bộ, tránh phải dùng `FutureBuilder` ở mọi thẻ số liệu.
class HealthRepository extends ChangeNotifier {
  HealthRepository({HealthStore? store})
      : _store = store ?? InMemoryHealthStore();

  final HealthStore _store;

  /// Store hiện tại dưới dạng [HealthSyncable] nếu nó hỗ trợ đồng bộ cloud.
  ///
  /// Đi qua `Object` vì Dart không tự ép kiểu `HealthStore` sang
  /// `HealthSyncable` (hai kiểu không có quan hệ kế thừa với nhau).
  HealthSyncable? get _syncable {
    final Object store = _store;
    return store is HealthSyncable ? store : null;
  }

  List<HealthMetric> _metrics = const [];
  bool _isLoading = true;
  bool _disposed = false;

  /// Người dùng đã được kéo dữ liệu từ cloud trong phiên này.
  String? _cloudPulledFor;

  List<HealthMetric> get metrics => _metrics;
  bool get isLoading => _isLoading;

  /// Đọc lại toàn bộ chỉ số của người dùng đang đăng nhập.
  ///
  /// Nếu người dùng chưa có chỉ số nào (tài khoản mẫu hoặc tài khoản vừa
  /// tạo), bộ số liệu khởi tạo được thêm vào để giao diện có dữ liệu hiển thị.
  Future<void> load(
    String userId, {
    double? heightCm,
    bool seedIfEmpty = true,
  }) async {
    _isLoading = true;
    notifyListeners();

    try {
      if (seedIfEmpty) {
        await _store.seedIfEmpty(userId);
      }

      if (heightCm != null && heightCm > 0) {
        final stored = await _store.byUser(userId);
        for (final m in stored.where((x) => x.type == HealthMetricType.weight)) {
          final bmiId = HealthMetric.bmiIdFor(m.id);
          if (!stored.any((x) => x.id == bmiId)) {
            await _store.insert(HealthMetric(
              id: bmiId,
              userId: m.userId,
              type: HealthMetricType.bmi,
              value: m.value / ((heightCm / 100) * (heightCm / 100)),
              recordedAt: m.recordedAt,
              source: 'derived',
            ));
          }
        }
      }

      _metrics = await _store.byUser(userId);
    } catch (e) {
      // Lỗi lưu trữ không được làm màn hình treo ở trạng thái đang tải.
      if (kDebugMode) {
        debugPrint('HealthRepository.load lỗi: ${e.runtimeType}');
      }
    } finally {
      _isLoading = false;
      if (!_disposed) notifyListeners();
    }

    // Lần tải đầu tiên của mỗi phiên: kéo dữ liệu từ cloud về rồi đẩy các thay
    // đổi còn tồn đọng lên. Chạy nền, không chặn giao diện.
    _maybeFirstCloudSync(userId, heightCm);
  }

  /// Chỉ đánh dấu đã kéo khi thực sự có thể kết nối cloud; nếu chưa (Firebase
  /// Auth chưa khôi phục phiên) thì lần `load` hoặc `retrySync` sau sẽ thử lại.
  void _maybeFirstCloudSync(String userId, double? heightCm) {
    if (_cloudPulledFor == userId) return;
    final syncable = _syncable;
    if (syncable == null || !syncable.canSync) return;
    _cloudPulledFor = userId;
    unawaited(_firstCloudSync(syncable, userId, heightCm));
  }

  Future<void> _firstCloudSync(
    HealthSyncable store,
    String userId,
    double? heightCm,
  ) async {
    final changed = await store.syncDown(userId);
    await store.syncUp(userId);
    if (changed > 0 && !_disposed && _cloudPulledFor == userId) {
      await load(userId, heightCm: heightCm);
    }
  }

  /// Đồng bộ hai chiều ngay (nút Sao lưu / Khôi phục, hoặc khi app mở lại).
  /// Trả về `true` nếu mọi thay đổi trên máy đã lên cloud.
  Future<bool> syncNow(String userId, {double? heightCm}) async {
    final syncable = _syncable;
    if (syncable == null) return false;
    final changed = await syncable.syncDown(userId);
    final ok = await syncable.syncUp(userId);
    if (changed > 0 && !_disposed) await load(userId, heightCm: heightCm);
    return ok;
  }

  /// Kéo dữ liệu từ cloud về, trả về số bản ghi thay đổi trên máy.
  Future<int> restoreFromCloud(String userId, {double? heightCm}) async {
    final syncable = _syncable;
    if (syncable == null) return 0;
    final changed = await syncable.syncDown(userId);
    if (changed > 0 && !_disposed) await load(userId, heightCm: heightCm);
    return changed;
  }

  /// Thử đẩy lại các thay đổi chưa đồng bộ (gọi khi app quay lại màn hình).
  Future<void> retrySync(String userId, {double? heightCm}) async {
    final syncable = _syncable;
    if (syncable == null) return;
    _maybeFirstCloudSync(userId, heightCm);
    await syncable.syncUp(userId);
  }

  /// Xóa dữ liệu khi đăng xuất để tài khoản sau không thấy số liệu cũ.
  void clear() {
    _metrics = const [];
    _isLoading = true;
    _cloudPulledFor = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  /// Thêm nhiều chỉ số cùng lúc (ví dụ dữ liệu mẫu) rồi cập nhật danh sách một
  /// lần, không bật trạng thái đang tải.
  Future<void> addAll(List<HealthMetric> items) async {
    if (items.isEmpty) return;
    for (final metric in items) {
      await _store.insert(metric);
    }
    _metrics = await _store.byUser(items.first.userId);
    if (!_disposed) notifyListeners();
  }

  static bool _isDemoId(String id) =>
      id.startsWith('demo-') || id.startsWith('demo_');

  /// Xóa toàn bộ dữ liệu mẫu (id bắt đầu bằng `demo-` hoặc `demo_`). Trả về số bản ghi đã xóa.
  Future<int> removeDemo(String userId) async {
    final demo = [
      for (final m in _metrics)
        if (_isDemoId(m.id)) m,
    ];
    for (final m in demo) {
      await _store.delete(m.id);
      await _store.delete(HealthMetric.bmiIdFor(m.id));
    }
    _metrics = await _store.byUser(userId);
    if (!_disposed) notifyListeners();
    return demo.length;
  }

  bool get hasDemoData => _metrics.any((m) => _isDemoId(m.id));

  /// Ghi (thêm mới hoặc thay thế theo id) một chỉ số rồi cập nhật danh sách
  /// mà KHÔNG bật trạng thái đang tải, nên giao diện không nháy khung chờ.
  /// Dùng cho dữ liệu ghi nền liên tục như số bước chân.
  Future<void> upsertQuiet(HealthMetric metric) async {
    await _store.insert(metric);
    _metrics = await _store.byUser(metric.userId);
    if (!_disposed) notifyListeners();
  }

  Future<void> addMetric(HealthMetric metric, {double? heightCm}) async {
    await _store.insert(metric);
    if (metric.type == HealthMetricType.weight && heightCm != null && heightCm > 0) {
      final bmiValue = metric.value / ((heightCm / 100) * (heightCm / 100));
      await _store.insert(HealthMetric(
        id: HealthMetric.bmiIdFor(metric.id),
        userId: metric.userId,
        type: HealthMetricType.bmi,
        value: bmiValue,
        recordedAt: metric.recordedAt,
        source: 'derived',
      ));
    }
    await load(metric.userId, heightCm: heightCm);
  }

  /// Tính lại toàn bộ bản ghi BMI dẫn xuất khi người dùng thay đổi chiều cao
  /// trong hồ sơ (`User.heightCm` là nguồn dữ liệu gốc duy nhất cho chiều cao).
  Future<void> recalculateAllBmi(
    String userId, {
    required double heightCm,
  }) async {
    final stored = await _store.byUser(userId);
    final weights = stored.where((x) => x.type == HealthMetricType.weight);
    for (final m in weights) {
      final bmiId = HealthMetric.bmiIdFor(m.id);
      if (heightCm > 0) {
        final bmiValue = m.value / ((heightCm / 100) * (heightCm / 100));
        final bmiMetric = HealthMetric(
          id: bmiId,
          userId: m.userId,
          type: HealthMetricType.bmi,
          value: bmiValue,
          recordedAt: m.recordedAt,
          source: 'derived',
        );
        if (stored.any((x) => x.id == bmiId)) {
          await _store.update(bmiMetric);
        } else {
          await _store.insert(bmiMetric);
        }
      } else {
        await _store.delete(bmiId);
      }
    }
    _metrics = await _store.byUser(userId);
    if (!_disposed) notifyListeners();
  }

  Future<void> updateMetric(HealthMetric metric, {double? heightCm}) async {
    await _store.update(metric);
    if (metric.type == HealthMetricType.weight) {
      final bmiId = HealthMetric.bmiIdFor(metric.id);
      if (heightCm != null && heightCm > 0) {
        final bmiValue = metric.value / ((heightCm / 100) * (heightCm / 100));
        final stored = await _store.byUser(metric.userId);
        final hasBmi = stored.any((x) => x.id == bmiId);
        final bmiMetric = HealthMetric(
          id: bmiId,
          userId: metric.userId,
          type: HealthMetricType.bmi,
          value: bmiValue,
          recordedAt: metric.recordedAt,
          source: 'derived',
        );
        if (hasBmi) {
          await _store.update(bmiMetric);
        } else {
          await _store.insert(bmiMetric);
        }
      } else {
        await _store.delete(bmiId);
      }
    }
    await load(metric.userId, heightCm: heightCm);
  }

  Future<void> deleteMetric(String id, String userId) async {
    await _store.delete(id);
    await _store.delete(HealthMetric.bmiIdFor(id));
    await load(userId);
  }

  /// Chỉ số mới nhất của một loại, chưa có thì trả về `null`.
  HealthMetric? latestOf(HealthMetricType type) {
    for (final metric in _metrics) {
      if (metric.type == type) return metric;
    }
    return null;
  }

  /// Giá trị hiển thị của loại chỉ số, chưa có dữ liệu thì trả về `--`.
  String displayOf(HealthMetricType type) {
    return latestOf(type)?.displayValue ?? '--';
  }

  /// So sánh chỉ số mới nhất với lần ghi trước đó.
  MetricTrend trendOf(HealthMetricType type) {
    final sameType =
        _metrics.where((metric) => metric.type == type).toList(growable: false);
    if (sameType.length < 2) {
      return const MetricTrend(difference: 0, hasPrevious: false);
    }
    return MetricTrend(
      difference: sameType[0].value - sameType[1].value,
      hasPrevious: true,
    );
  }

  /// Chỉ số cân nặng trong 7 lần ghi gần nhất, cũ nhất xếp trước, dùng để vẽ
  /// biểu đồ đường trên màn hình Sức khỏe.
  List<HealthMetric> weightHistory({int limit = 7}) {
    final weights = _metrics
        .where((metric) => metric.type == HealthMetricType.weight)
        .take(limit)
        .toList();
    return weights.reversed.toList();
  }

  /// Lịch sử ghi nhận gần đây, mới nhất xếp trước.
  List<HealthMetric> recentHistory({int limit = 3}) {
    return _metrics.where((m) => !m.type.isDerived).take(limit).toList();
  }

  /// Lấy chuỗi dữ liệu theo thời gian của một chỉ số nhất định trong khoảng [days] ngày.
  List<HealthMetric> seriesOf(HealthMetricType type, {required int days, DateTime? now}) {
    final endDate = now ?? DateTime.now();
    final startDate = endDate.subtract(Duration(days: days));
    final filtered = _metrics.where((m) =>
        m.type == type &&
        m.recordedAt.isAfter(startDate) &&
        (m.recordedAt.isBefore(endDate) || m.recordedAt.isAtSameMomentAs(endDate))).toList();
    return filtered.reversed.toList();
  }
}