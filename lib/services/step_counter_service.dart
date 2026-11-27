import 'package:flutter/foundation.dart';

import '../data/app_settings_store.dart';
import '../data/health_repository.dart';
import '../models/health_metric.dart';

/// Quản lý số bước chân trong ngày lưu xuống SQLite `app_settings` và
/// đồng bộ tự động thành bản ghi [HealthMetricType.steps] trong [HealthRepository].
class StepCounterService extends ChangeNotifier {
  StepCounterService._();

  static final StepCounterService instance = StepCounterService._();

  static const int defaultGoal = 8000;

  int _todaySteps = 0;
  String? _loadedUserId;

  int get todaySteps => _todaySteps;

  static String _dayKey(DateTime day) =>
      '${day.year}-${day.month.toString().padLeft(2, '0')}-${day.day.toString().padLeft(2, '0')}';

  static String _settingKey(DateTime day) => 'daily_steps_${_dayKey(day)}';

  Future<void> load(String userId, {HealthRepository? health}) async {
    _loadedUserId = userId;
    final key = _settingKey(DateTime.now());
    final raw = await AppSettingsStore.instance.getString(key, userId: userId);
    var steps = int.tryParse(raw ?? '') ?? 0;

    final latestMetric = health?.latestOf(HealthMetricType.steps);
    final now = DateTime.now();
    if (latestMetric != null &&
        latestMetric.recordedAt.year == now.year &&
        latestMetric.recordedAt.month == now.month &&
        latestMetric.recordedAt.day == now.day &&
        latestMetric.value.round() > steps) {
      steps = latestMetric.value.round();
    }

    _todaySteps = steps;
    notifyListeners();
  }

  /// Cộng thêm [delta] bước và cập nhật đồng thời vào `HealthRepository`.
  Future<void> addSteps(
    String userId,
    int delta, {
    HealthRepository? health,
    double? heightCm,
  }) async {
    if (_loadedUserId != userId) {
      await load(userId, health: health);
    }
    final now = DateTime.now();
    final next = (_todaySteps + delta).clamp(0, 100000);
    _todaySteps = next;
    notifyListeners();

    await AppSettingsStore.instance.setString(
      _settingKey(now),
      '$next',
      userId: userId,
    );

    if (health != null) {
      final metricId = 'steps-$userId-${_dayKey(now)}';
      final metric = HealthMetric(
        id: metricId,
        userId: userId,
        type: HealthMetricType.steps,
        value: next.toDouble(),
        recordedAt: now,
        note: 'Ghi nhận bước chân hằng ngày',
      );
      final exists = health.metrics.any((m) => m.id == metricId);
      if (exists) {
        await health.updateMetric(metric, heightCm: heightCm);
      } else {
        await health.addMetric(metric, heightCm: heightCm);
      }
    }
  }

  void syncTotal(String userId, int totalSteps) {
    _loadedUserId = userId;
    final next = totalSteps.clamp(0, 150000);
    if (_todaySteps == next) return;
    _todaySteps = next;
    notifyListeners();
    AppSettingsStore.instance
        .setString(_settingKey(DateTime.now()), '$next', userId: userId)
        .ignore();
  }

  void clear() {
    _todaySteps = 0;
    _loadedUserId = null;
    notifyListeners();
  }
}
