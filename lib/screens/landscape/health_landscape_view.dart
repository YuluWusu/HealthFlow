import 'package:flutter/material.dart';

import '../../data/app_scope.dart';
import '../../data/auth_scope.dart';
import '../../data/health_repository.dart';
import '../../data/nutrition_repository.dart';
import '../../data/step_tracker.dart';
import '../../data/workout_repository.dart';
import '../../design_system/design_system.dart';
import '../../models/health_metric.dart';
import '../../models/user.dart';
import '../../services/audio_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/health_analyzer.dart';
import '../../utils/health_assessor.dart';
import '../../widgets/adaptive_layout.dart';
import '../../widgets/health_dashboard/health_daily_activity_card.dart';
import '../../widgets/health_dashboard/health_score_dashboard_card.dart';
import '../../widgets/health_dashboard/interactive_metric_chart.dart';
import '../../widgets/health_insight_card.dart';
import '../../widgets/health_smart_tools.dart';
import '../../widgets/health_visuals.dart';
import '../../widgets/screen_backdrop.dart';
import '../../widgets/smart_health_checkin_card.dart';
import '../health_report_sheet.dart';
import '../health_screen.dart';

/// ============================================================================
/// GIAO DIỆN NẰM NGANG — MODULE SỨC KHỎE
///
/// Bố cục 2 cột (mỗi cột tự cuộn riêng nên không tràn trên màn hình thấp):
///  • Cột trái  — tổng quan: thẻ tình trạng chung, bước chân, công cụ thông
///    minh, lời khuyên & cảnh báo.
///  • Cột phải  — chi tiết: chọn chỉ số + khoảng thời gian, biểu đồ xu hướng,
///    vài lần ghi gần nhất và nút mở màn hình đầy đủ để thêm / sửa / xóa.
///
/// `MainScreen` tự chuyển sang widget này khi điện thoại xoay ngang. Toàn bộ
/// giao diện ngang của module nằm gọn trong file này (đúng quy ước trong
/// `lib/screens/landscape/README.md`). Việc thêm / sửa / xóa chỉ số dùng lại
/// `HealthScreen` nên không nhân đôi logic kiểm tra dữ liệu.
/// ============================================================================
class HealthLandscapeView extends StatelessWidget {
  const HealthLandscapeView({super.key});

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final user = AuthScope.of(context, listen: false).currentUser;

    // ScreenBackdrop cần một DefaultTabController phía trên (như HealthScreen).
    return DefaultTabController(
      length: 1,
      child: ScreenBackdrop(
        assets: const [HFAssets.healthBackdrop],
        fallbackColor: HFColors.deepEmerald,
        overlayColors: const [Color(0xAD064833), Color(0xD6081C15)],
        child: Material(
          type: MaterialType.transparency,
          child: ListenableBuilder(
            listenable: app.health,
            builder: (context, _) {
              if (app.health.isLoading) return const HealthSkeleton();
              return SafeArea(
                // Hai bên đã do thanh điều hướng của MainScreen lo.
                left: false,
                right: false,
                child: AdaptiveTwoPane(
                  left: _SummaryPane(
                    health: app.health,
                    nutrition: app.nutrition,
                    workout: app.workout,
                    steps: app.steps,
                    user: user,
                  ),
                  right: _DetailPane(health: app.health, user: user),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Cột trái: tổng quan
// -----------------------------------------------------------------------------

class _SummaryPane extends StatelessWidget {
  const _SummaryPane({
    required this.health,
    required this.nutrition,
    required this.workout,
    required this.steps,
    required this.user,
  });

  final HealthRepository health;
  final NutritionRepository nutrition;
  final WorkoutRepository workout;
  final StepTracker steps;
  final User? user;

  @override
  Widget build(BuildContext context) {
    final insights = HealthAnalyzer.analyze(health.metrics, user?.heightCm);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const Expanded(
              child: Text(
                'Sức khỏe',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
            ),
            IconButton(
              tooltip: 'Báo cáo cho bác sĩ (PDF)',
              icon: const Icon(
                Icons.picture_as_pdf_outlined,
                color: Colors.white,
              ),
              onPressed: () {
                AudioService().playTap();
                showHealthReportSheet(context);
              },
            ),
          ],
        ),
        const SizedBox(height: 8),
        HealthScoreDashboardCard(
          health: health,
          nutrition: nutrition,
          workout: workout,
          steps: steps,
          user: user,
        ),
        const SizedBox(height: 14),
        const SmartHealthCheckinCard(),
        const SizedBox(height: 14),
        HealthDailyActivityCard(
          tracker: steps,
          health: health,
          workout: workout,
          user: user,
        ),
        const SizedBox(height: 16),
        const _SectionLabel('Công cụ thông minh'),
        const HealthSmartTools(),
        const SizedBox(height: 16),
        const _SectionLabel('Lời khuyên & Cảnh báo Sức khỏe'),
        for (final insight in insights)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: HealthInsightCard(insight: insight),
          ),
      ],
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 10),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.bold,
          color: Colors.white,
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Cột phải: chi tiết một chỉ số
// -----------------------------------------------------------------------------

class _DetailPane extends StatefulWidget {
  const _DetailPane({required this.health, required this.user});

  final HealthRepository health;
  final User? user;

  @override
  State<_DetailPane> createState() => _DetailPaneState();
}

class _DetailPaneState extends State<_DetailPane> {
  static const _rangeOptions = [7, 30, 90, 180, 365];

  HealthMetricType _type = HealthMetricType.weight;
  int _days = 30;

  void _openFullScreen() {
    AudioService().playTap();
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const HealthScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isPressure = _type == HealthMetricType.bloodPressure;
    var series = widget.health.seriesOf(_type, days: _days);
    if (isPressure) {
      series = series.where((m) => m.valueSecondary != null).toList();
    }
    final recent = [
      for (final m in widget.health.metrics)
        if (!m.type.isDerived) m,
    ].take(4).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final type in HealthMetricType.values)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(type.label),
                    selected: _type == type,
                    showCheckmark: false,
                    backgroundColor: Colors.white,
                    selectedColor: AppTheme.primary,
                    side: const BorderSide(color: AppTheme.primary),
                    labelStyle: TextStyle(
                      fontSize: 12.5,
                      fontWeight:
                          _type == type ? FontWeight.bold : FontWeight.normal,
                      color:
                          _type == type ? Colors.white : AppTheme.textPrimary,
                    ),
                    onSelected: (_) => setState(() => _type = type),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final days in _rangeOptions)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    label: Text(
                      days == 180
                          ? '6 tháng'
                          : (days == 365
                              ? '1 năm'
                              : (days == 90 ? '3 tháng' : '$days ngày')),
                    ),
                    selected: _days == days,
                    showCheckmark: false,
                    backgroundColor: Colors.white.withValues(alpha: 0.92),
                    selectedColor: HFColors.primary,
                    side: BorderSide.none,
                    labelStyle: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: _days == days ? Colors.white : HFColors.textPrimary,
                    ),
                    onSelected: (_) => setState(() => _days = days),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _ChartCard(
          type: _type,
          days: _days,
          series: series,
          heightCm: widget.user?.heightCm,
        ),
        const SizedBox(height: 12),
        _RecentCard(items: recent),
        const SizedBox(height: 12),
        SizedBox(
          height: 48,
          child: ElevatedButton.icon(
            onPressed: _openFullScreen,
            icon: const Icon(Icons.add_rounded),
            label: const Text(
              'Thêm / sửa chỉ số',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.primary,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// Thẻ biểu đồ
// -----------------------------------------------------------------------------

class _ChartCard extends StatelessWidget {
  const _ChartCard({
    required this.type,
    required this.days,
    required this.series,
    required this.heightCm,
  });

  final HealthMetricType type;
  final int days;
  final List<HealthMetric> series;
  final double? heightCm;

  @override
  Widget build(BuildContext context) {
    if (series.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: AppTheme.surface,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Column(
          children: [
            const HealthEmptyArt(size: 72, color: AppTheme.primary),
            const SizedBox(height: 8),
            Text(
              'Chưa có dữ liệu ${type.label.toLowerCase()} '
              'trong $days ngày gần nhất.',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 13,
                color: AppTheme.textSecondary,
              ),
            ),
          ],
        ),
      );
    }

    final isPressure = type == HealthMetricType.bloodPressure;
    final digits = _digitsOf(type);
    String fmt(double v) => v.toStringAsFixed(digits);

    final last = series.last;
    final status = HealthAssessor.assess(last);
    final bigValue = isPressure
        ? '${fmt(last.value)}/${fmt(last.valueSecondary!)}'
        : fmt(last.value);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  type.label,
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.textPrimary,
                  ),
                ),
              ),
              Text(
                '${series.length} lần ghi',
                style: const TextStyle(
                  fontSize: 11,
                  color: AppTheme.textSecondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                bigValue,
                style: const TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.textPrimary,
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(left: 5, bottom: 4),
                child: Text(
                  type.unit,
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: AppTheme.textSecondary,
                  ),
                ),
              ),
              const Spacer(),
              if (status.level != HealthLevel.unknown)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text(
                    status.label,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: _levelColor(status.level),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          InteractiveMetricChart(
            series: series,
            type: type,
            primaryColor: _colorOf(type),
            fractionDigits: digits,
            userHeightCm: heightCm,
            height: 156,
          ),
          const SizedBox(height: 6),
          Text(
            'Chạm/kéo xem chi tiết. Vùng xanh là khoảng bình thường.',
            style: TextStyle(
              fontSize: 10.5,
              color: AppTheme.textSecondary.withValues(alpha: 0.9),
            ),
          ),
        ],
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Vài lần ghi gần nhất
// -----------------------------------------------------------------------------

class _RecentCard extends StatelessWidget {
  const _RecentCard({required this.items});

  final List<HealthMetric> items;

  static String _formatDate(DateTime d) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(d.day)}/${two(d.month)} ${two(d.hour)}:${two(d.minute)}';
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Ghi nhận gần đây',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.bold,
              color: AppTheme.textPrimary,
            ),
          ),
          const SizedBox(height: 6),
          if (items.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 10),
              child: Text(
                'Chưa có lần ghi nhận nào.',
                style: TextStyle(fontSize: 12.5, color: AppTheme.textSecondary),
              ),
            )
          else
            for (final m in items)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Row(
                  children: [
                    Icon(_iconOf(m.type), size: 18, color: _colorOf(m.type)),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        m.type.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                    ),
                    Text(
                      _formatDate(m.recordedAt),
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      m.displayValue,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: _colorOf(m.type),
                      ),
                    ),
                  ],
                ),
              ),
        ],
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Tiện ích nhỏ dùng trong file
// -----------------------------------------------------------------------------

Color _levelColor(HealthLevel level) {
  switch (level) {
    case HealthLevel.normal:
      return AppTheme.primary;
    case HealthLevel.caution:
      return AppTheme.orange;
    case HealthLevel.alert:
      return AppTheme.danger;
    default:
      return AppTheme.textSecondary;
  }
}

Color _colorOf(HealthMetricType type) {
  switch (type) {
    case HealthMetricType.bloodPressure:
      return AppTheme.pink;
    case HealthMetricType.heartRate:
      return AppTheme.orange;
    case HealthMetricType.bloodGlucose:
      return AppTheme.purple;
    case HealthMetricType.steps:
    case HealthMetricType.bmi:
      return AppTheme.primary;
    default:
      return AppTheme.blue;
  }
}

IconData _iconOf(HealthMetricType type) {
  switch (type) {
    case HealthMetricType.weight:
      return Icons.monitor_weight_outlined;
    case HealthMetricType.bloodPressure:
      return Icons.favorite_outline_rounded;
    case HealthMetricType.heartRate:
      return Icons.monitor_heart_outlined;
    case HealthMetricType.bloodGlucose:
      return Icons.bloodtype_outlined;
    case HealthMetricType.sleep:
      return Icons.bedtime_outlined;
    case HealthMetricType.steps:
      return Icons.directions_walk_rounded;
    case HealthMetricType.bmi:
      return Icons.accessibility_new_rounded;
  }
}

int _digitsOf(HealthMetricType type) {
  switch (type) {
    case HealthMetricType.weight:
    case HealthMetricType.sleep:
    case HealthMetricType.bmi:
      return 1;
    default:
      return 0;
  }
}
