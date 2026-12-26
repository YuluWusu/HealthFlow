import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../data/health_repository.dart';
import '../../data/nutrition_repository.dart';
import '../../data/step_tracker.dart';
import '../../data/workout_repository.dart';
import '../../design_system/design_system.dart';
import '../../models/health_metric.dart';
import '../../models/user.dart';
import '../../utils/health_assessor.dart';

/// Danh sách 6 chỉ số sức khỏe cốt lõi có thể đưa vào vòng tròn theo dõi.
const List<HealthMetricType> kTrackableRingMetrics = [
  HealthMetricType.weight,
  HealthMetricType.bmi,
  HealthMetricType.bloodPressure,
  HealthMetricType.heartRate,
  HealthMetricType.bloodGlucose,
  HealthMetricType.sleep,
];

const String _kRingPrefsKey = 'health_ring_tracked_types_v1';

class _RingMetricEntry {
  const _RingMetricEntry({
    required this.type,
    required this.label,
    required this.hasData,
    required this.level,
    required this.valueText,
    required this.statusLabel,
  });

  final HealthMetricType type;
  final String label;
  final bool hasData;
  final HealthLevel level;
  final String valueText;
  final String statusLabel;

  bool get needsAttention =>
      hasData && (level == HealthLevel.caution || level == HealthLevel.alert);

  Color get segmentColor {
    if (!hasData) return Colors.white.withValues(alpha: 0.18);
    switch (level) {
      case HealthLevel.normal:
        return HFColors.emeraldDarkAccent;
      case HealthLevel.caution:
        return HFColors.warning;
      case HealthLevel.alert:
        return const Color(0xFFFF7A7A);
      case HealthLevel.unknown:
        return Colors.white.withValues(alpha: 0.22);
    }
  }
}

/// Vòng tròn tổng hợp tiến độ nhập & trạng thái các chỉ số sức khỏe (tùy chỉnh được):
/// - Mỗi cung trên vòng tròn đại diện cho 1 chỉ số người dùng chọn theo dõi.
/// - Màu từng cung phản ánh trạng thái thực tế: Xanh ngọc (ổn định), Vàng (cần lưu ý),
///   Đỏ san hô (cảnh báo), Xám mờ (chưa nhập).
/// - Ở giữa hiển thị rõ `X/Y` chỉ số đã nhập (không dùng điểm /100).
/// - Cho phép bấm "Tùy chỉnh" để chọn chỉ số theo dõi & lưu vào `SharedPreferences`.
class HealthScoreDashboardCard extends StatefulWidget {
  const HealthScoreDashboardCard({
    super.key,
    required this.health,
    required this.nutrition,
    required this.workout,
    required this.steps,
    required this.user,
    this.onSelectMetric,
  });

  final HealthRepository health;
  final NutritionRepository nutrition;
  final WorkoutRepository workout;
  final StepTracker steps;
  final User? user;

  /// Callback khi người dùng chạm vào chip của một chỉ số (chưa nhập hoặc cần chú ý).
  final ValueChanged<HealthMetricType>? onSelectMetric;

  @override
  State<HealthScoreDashboardCard> createState() =>
      _HealthScoreDashboardCardState();
}

class _HealthScoreDashboardCardState extends State<HealthScoreDashboardCard> {
  List<HealthMetricType> _tracked = List<HealthMetricType>.from(
    kTrackableRingMetrics,
  );

  String get _scopedPrefsKey {
    final uid = widget.user?.id.trim();
    if (uid == null || uid.isEmpty) return _kRingPrefsKey;
    return '${_kRingPrefsKey}_$uid';
  }

  @override
  void initState() {
    super.initState();
    _loadPrefs();
  }

  @override
  void didUpdateWidget(covariant HealthScoreDashboardCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.user?.id != widget.user?.id) {
      _loadPrefs();
    }
  }

  Future<void> _loadPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final key = _scopedPrefsKey;
      final saved = prefs.containsKey(key)
          ? prefs.getStringList(key)
          : (key == _kRingPrefsKey ? null : prefs.getStringList(_kRingPrefsKey));
      if (saved == null || saved.isEmpty || !mounted) {
        if (mounted) {
          setState(() => _tracked = List<HealthMetricType>.from(kTrackableRingMetrics));
        }
        return;
      }
      final parsed = saved
          .map(HealthMetricType.fromStoreName)
          .where((t) => kTrackableRingMetrics.contains(t))
          .toList();
      if (parsed.isNotEmpty) {
        setState(() => _tracked = parsed);
      }
    } catch (_) {
      // Giữ mặc định nếu SharedPreferences chưa sẵn sàng trong test.
    }
  }

  Future<void> _savePrefs(List<HealthMetricType> next) async {
    setState(() => _tracked = next);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(
        _scopedPrefsKey,
        next.map((e) => e.storeName).toList(),
      );
    } catch (_) {
      // Bỏ qua lỗi lưu trong môi trường test tối giản.
    }
  }

  Future<void> _openCustomizeSheet() async {
    final current = Set<HealthMetricType>.from(_tracked);
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModal) {
            final isDark = HFColors.isDark(ctx);
            final surface = HFColors.surfaceOf(ctx);
            final textPrimary = HFColors.textPrimaryOf(ctx);
            final textSecondary = HFColors.textSecondaryOf(ctx);
            final border = HFColors.borderOf(ctx);
            final accent = HFColors.primaryOf(ctx);

            return Container(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
              decoration: BoxDecoration(
                color: surface,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(26),
                ),
              ),
              child: SafeArea(
                top: false,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: isDark ? Colors.white24 : Colors.black12,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Tùy chỉnh vòng tròn sức khỏe',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Chọn các chỉ số bạn muốn hiển thị và theo dõi trạng thái mỗi ngày (tối thiểu 1 chỉ số).',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: textSecondary,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 14),
                    for (final type in kTrackableRingMetrics) ...[
                      InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () {
                          setModal(() {
                            if (current.contains(type)) {
                              if (current.length > 1) current.remove(type);
                            } else {
                              current.add(type);
                            }
                          });
                        },
                        child: Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 11,
                          ),
                          decoration: BoxDecoration(
                            color: current.contains(type)
                                ? HFColors.primary
                                    .withValues(alpha: isDark ? 0.22 : 0.08)
                                : HFColors.elevatedSurfaceOf(ctx),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: current.contains(type) ? accent : border,
                            ),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                current.contains(type)
                                    ? Icons.check_circle_rounded
                                    : Icons.radio_button_unchecked_rounded,
                                color: current.contains(type)
                                    ? accent
                                    : textSecondary,
                                size: 22,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  type.label,
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: textPrimary,
                                  ),
                                ),
                              ),
                              if (type.unit.isNotEmpty)
                                Text(
                                  type.unit,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: textSecondary,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: () {
                          final ordered = kTrackableRingMetrics
                              .where(current.contains)
                              .toList();
                          Navigator.pop(ctx);
                          _savePrefs(ordered);
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: HFColors.primary,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                        child: const Text(
                          'Áp dụng',
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  HealthMetric? _latestOf(List<HealthMetric> all, HealthMetricType type) {
    HealthMetric? best;
    for (final m in all) {
      if (m.type != type) continue;
      if (best == null || m.recordedAt.isAfter(best.recordedAt)) {
        best = m;
      }
    }
    return best;
  }

  String _shortLabel(HealthMetricType type) {
    switch (type) {
      case HealthMetricType.weight:
        return 'Cân nặng';
      case HealthMetricType.bmi:
        return 'BMI';
      case HealthMetricType.bloodPressure:
        return 'Huyết áp';
      case HealthMetricType.heartRate:
        return 'Nhịp tim';
      case HealthMetricType.bloodGlucose:
        return 'Đường huyết';
      case HealthMetricType.sleep:
        return 'Giấc ngủ';
      case HealthMetricType.steps:
        return 'Vận động';
    }
  }

  _RingMetricEntry _evaluate(HealthMetricType type, List<HealthMetric> metrics) {
    final latest = _latestOf(metrics, type);
    final label = _shortLabel(type);

    if (type == HealthMetricType.bmi) {
      final bmiVal = widget.user?.bmi ?? latest?.value;
      if (bmiVal == null || bmiVal <= 0) {
        return _RingMetricEntry(
          type: type,
          label: label,
          hasData: false,
          level: HealthLevel.unknown,
          valueText: 'Chưa nhập',
          statusLabel: 'Chưa có dữ liệu',
        );
      }
      final status = HealthAssessor.bmi(bmiVal);
      return _RingMetricEntry(
        type: type,
        label: label,
        hasData: true,
        level: status.level,
        valueText: bmiVal.toStringAsFixed(1),
        statusLabel: status.label,
      );
    }

    if (latest == null) {
      return _RingMetricEntry(
        type: type,
        label: label,
        hasData: false,
        level: HealthLevel.unknown,
        valueText: 'Chưa nhập',
        statusLabel: 'Chưa có dữ liệu',
      );
    }

    switch (type) {
      case HealthMetricType.weight:
        final bmiVal = widget.user?.bmi;
        final status = bmiVal != null && bmiVal > 0
            ? HealthAssessor.bmi(bmiVal)
            : const HealthStatus('Đã cập nhật', HealthLevel.normal);
        return _RingMetricEntry(
          type: type,
          label: label,
          hasData: true,
          level: status.level,
          valueText: '${latest.value.toStringAsFixed(1)} kg',
          statusLabel: status.label,
        );
      case HealthMetricType.bloodPressure:
        final dia = latest.valueSecondary ?? 0;
        final status = HealthAssessor.bloodPressure(latest.value, dia);
        return _RingMetricEntry(
          type: type,
          label: label,
          hasData: true,
          level: status.level,
          valueText: '${latest.value.round()}/${dia.round()}',
          statusLabel: status.label,
        );
      case HealthMetricType.heartRate:
        final status = HealthAssessor.heartRate(latest.value);
        return _RingMetricEntry(
          type: type,
          label: label,
          hasData: true,
          level: status.level,
          valueText: '${latest.value.round()} bpm',
          statusLabel: status.label,
        );
      case HealthMetricType.bloodGlucose:
        final status = HealthAssessor.bloodGlucose(latest.value);
        return _RingMetricEntry(
          type: type,
          label: label,
          hasData: true,
          level: status.level,
          valueText: '${latest.value.round()} mg/dL',
          statusLabel: status.label,
        );
      case HealthMetricType.sleep:
        final status = HealthAssessor.sleep(latest.value);
        final v = latest.value;
        final text = v % 1 == 0
            ? '${v.toInt()} giờ'
            : '${v.toStringAsFixed(1)} giờ';
        return _RingMetricEntry(
          type: type,
          label: label,
          hasData: true,
          level: status.level,
          valueText: text,
          statusLabel: status.label,
        );
      case HealthMetricType.bmi:
      case HealthMetricType.steps:
        return _RingMetricEntry(
          type: type,
          label: label,
          hasData: true,
          level: HealthLevel.normal,
          valueText: '${latest.value.round()}',
          statusLabel: 'Đã cập nhật',
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        widget.health,
        widget.nutrition,
        widget.workout,
        widget.steps,
      ]),
      builder: (context, _) {
        final entries = [
          for (final type in _tracked) _evaluate(type, widget.health.metrics),
        ];
        final totalCount = entries.length;
        final recordedCount = entries.where((e) => e.hasData).length;
        final attentionEntries =
            entries.where((e) => e.needsAttention).toList(growable: false);
        final missingEntries =
            entries.where((e) => !e.hasData).toList(growable: false);

        final String headline;
        final Color headlineColor;
        final String summary;

        if (recordedCount == 0) {
          headline = 'Chưa có dữ liệu';
          headlineColor = Colors.white;
          summary =
              'Hãy bắt đầu nhập các chỉ số cơ bản để theo dõi tình trạng sức khỏe.';
        } else if (attentionEntries.isNotEmpty) {
          headline = '${attentionEntries.length} chỉ số cần chú ý';
          headlineColor = attentionEntries
                  .any((e) => e.level == HealthLevel.alert)
              ? const Color(0xFFFF8A8A)
              : HFColors.warning;
          final names = attentionEntries
              .take(3)
              .map((e) => '${e.label} (${e.valueText})')
              .join(', ');
          summary = 'Nên theo dõi: $names.';
        } else if (missingEntries.isNotEmpty) {
          headline = 'Các chỉ số đã nhập ổn định';
          headlineColor = HFColors.emeraldDarkAccent;
          summary =
              'Còn ${missingEntries.length} chỉ số chưa nhập (${missingEntries.take(2).map((e) => e.label).join(', ')}).';
        } else {
          headline = 'Tất cả chỉ số đều ổn định';
          headlineColor = HFColors.emeraldDarkAccent;
          summary = 'Bạn đã cập nhật đầy đủ các chỉ số đang theo dõi.';
        }

        final calGoal = (widget.user != null && widget.user!.dailyCalorieGoal > 0)
            ? widget.user!.dailyCalorieGoal
            : 2000;
        final calIn = widget.nutrition.summary.calories;
        final waterMl = widget.nutrition.waterMl;

        return ClipRRect(
          borderRadius: HFRadius.large,
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                borderRadius: HFRadius.large,
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Colors.white.withValues(alpha: 0.17),
                    HFColors.teal.withValues(alpha: 0.14),
                  ],
                ),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.24),
                  width: 1.2,
                ),
                boxShadow: HFShadows.floating(isDark: true),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Vòng tròn phân đoạn hiển thị số chỉ số đã nhập & trạng thái từng chỉ số
                      SizedBox(
                        width: 108,
                        height: 108,
                        child: TweenAnimationBuilder<double>(
                          tween: Tween<double>(begin: 0, end: 1),
                          duration: HFMotion.of(context, HFMotion.chart),
                          curve: HFMotion.standard,
                          builder: (context, t, _) {
                            return CustomPaint(
                              painter: _SegmentedMetricsRingPainter(
                                colors: [
                                  for (final e in entries) e.segmentColor,
                                ],
                                progress: t,
                              ),
                              child: Center(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      '$recordedCount/$totalCount',
                                      style: const TextStyle(
                                        fontFamily: HFTypography.fontFamily,
                                        fontSize: 24,
                                        fontWeight: FontWeight.w800,
                                        color: Colors.white,
                                        height: 1,
                                        fontFeatures: [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    const Text(
                                      'đã nhập',
                                      style: TextStyle(
                                        fontFamily: HFTypography.fontFamily,
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w600,
                                        color: Colors.white70,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Expanded(
                                  child: Text(
                                    'CHỈ SỐ SỨC KHỎE',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontFamily: HFTypography.fontFamily,
                                      fontSize: 10,
                                      letterSpacing: 0.9,
                                      fontWeight: FontWeight.w700,
                                      color: Colors.white60,
                                    ),
                                  ),
                                ),
                                InkWell(
                                  onTap: _openCustomizeSheet,
                                  borderRadius: HFRadius.full,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 3.5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.white.withValues(alpha: 0.16),
                                      borderRadius: HFRadius.full,
                                      border: Border.all(
                                        color: Colors.white.withValues(alpha: 0.22),
                                      ),
                                    ),
                                    child: const Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          Icons.tune_rounded,
                                          size: 12,
                                          color: Colors.white,
                                        ),
                                        SizedBox(width: 4),
                                        Text(
                                          'Tùy chỉnh',
                                          style: TextStyle(
                                            fontSize: 10,
                                            fontWeight: FontWeight.w700,
                                            color: Colors.white,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              headline,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontFamily: HFTypography.fontFamily,
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                color: headlineColor,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              summary,
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontFamily: HFTypography.fontFamily,
                                fontSize: 11.5,
                                height: 1.35,
                                color: Colors.white70,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  // Chip trạng thái từng chỉ số — chạm vào để ghi nhanh hoặc cập nhật
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final e in entries)
                        InkWell(
                          borderRadius: HFRadius.full,
                          onTap: widget.onSelectMetric == null
                              ? null
                              : () => widget.onSelectMetric!(
                                    e.type == HealthMetricType.bmi
                                        ? HealthMetricType.weight
                                        : e.type,
                                  ),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8.5,
                              vertical: 4.5,
                            ),
                            decoration: BoxDecoration(
                              color: e.needsAttention
                                  ? e.segmentColor.withValues(alpha: 0.22)
                                  : Colors.white.withValues(alpha: 0.12),
                              borderRadius: HFRadius.full,
                              border: Border.all(
                                color: e.needsAttention
                                    ? e.segmentColor.withValues(alpha: 0.55)
                                    : Colors.white.withValues(alpha: 0.14),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 6.5,
                                  height: 6.5,
                                  decoration: BoxDecoration(
                                    color: e.segmentColor,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  e.hasData
                                      ? '${e.label}: ${e.valueText}'
                                      : '${e.label}: Chưa nhập',
                                  style: TextStyle(
                                    fontFamily: HFTypography.fontFamily,
                                    fontSize: 10.5,
                                    fontWeight: e.needsAttention
                                        ? FontWeight.w800
                                        : FontWeight.w600,
                                    color: e.hasData
                                        ? Colors.white
                                        : Colors.white70,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Container(
                    height: 1,
                    color: Colors.white.withValues(alpha: 0.14),
                  ),
                  const SizedBox(height: 10),
                  // Dải liên kết chéo dữ liệu thật từ Dinh dưỡng & Tập luyện
                  Row(
                    children: [
                      Expanded(
                        child: _CrossModuleStat(
                          icon: HFIcons.calories,
                          color: HFColors.calorieLight,
                          value: '$calIn/$calGoal',
                          label: 'kcal nạp',
                        ),
                      ),
                      Expanded(
                        child: _CrossModuleStat(
                          icon: HFIcons.hydration,
                          color: const Color(0xFF7DD3FC),
                          value: '$waterMl ml',
                          label: 'Nước uống',
                        ),
                      ),
                      Expanded(
                        child: _CrossModuleStat(
                          icon: HFIcons.activity,
                          color: HFColors.emeraldDarkAccent,
                          value: '${widget.workout.minutesToday}p',
                          label: '${widget.workout.caloriesBurnedToday} kcal đốt',
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _CrossModuleStat extends StatelessWidget {
  const _CrossModuleStat({
    required this.icon,
    required this.color,
    required this.value,
    required this.label,
  });

  final IconData icon;
  final Color color;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 15, color: color),
        const SizedBox(width: 5),
        Flexible(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontFamily: HFTypography.fontFamily,
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontFamily: HFTypography.fontFamily,
                  fontSize: 9.5,
                  color: Colors.white70,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SegmentedMetricsRingPainter extends CustomPainter {
  const _SegmentedMetricsRingPainter({
    required this.colors,
    required this.progress,
  });

  final List<Color> colors;
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    const stroke = 9.5;
    final radius = (math.min(size.width, size.height) - stroke) / 2;
    if (radius <= 0 || colors.isEmpty) return;

    final rect = Rect.fromCircle(center: center, radius: radius);
    final n = colors.length;
    final gap = n > 1 ? 0.14 : 0.0;
    final segSweep = ((2 * math.pi) - (n * gap)) / n;
    final startBase = -math.pi / 2 + gap / 2;

    for (var i = 0; i < n; i++) {
      final start = startBase + i * (segSweep + gap);
      // Vẽ cung nền mờ cố định
      canvas.drawArc(
        rect,
        start,
        segSweep,
        false,
        Paint()
          ..color = Colors.white.withValues(alpha: 0.14)
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke
          ..strokeCap = StrokeCap.round,
      );
      // Vẽ cung màu theo trạng thái có animation
      final animatedSweep = segSweep * progress.clamp(0.0, 1.0);
      if (animatedSweep > 0.01) {
        canvas.drawArc(
          rect,
          start,
          animatedSweep,
          false,
          Paint()
            ..color = colors[i]
            ..style = PaintingStyle.stroke
            ..strokeWidth = stroke
            ..strokeCap = StrokeCap.round,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _SegmentedMetricsRingPainter old) {
    if (old.progress != progress || old.colors.length != colors.length) {
      return true;
    }
    for (var i = 0; i < colors.length; i++) {
      if (old.colors[i] != colors[i]) return true;
    }
    return false;
  }
}
