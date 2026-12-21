import 'package:flutter/material.dart';

import '../../data/app_scope.dart';
import '../../data/auth_scope.dart';
import '../../data/health_repository.dart';
import '../../data/step_tracker.dart';
import '../../models/health_metric.dart';
import '../../models/user.dart';
import '../../services/audio_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/health_analyzer.dart';
import '../../utils/health_assessor.dart';
import '../../widgets/adaptive_layout.dart';
import '../../widgets/health_hero_card.dart';
import '../../widgets/health_insight_card.dart';
import '../../widgets/health_smart_tools.dart';
import '../../widgets/health_visuals.dart';
import '../../widgets/screen_backdrop.dart';
import '../../widgets/smart_health_checkin_card.dart';
import '../../widgets/steps_card.dart';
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
        assets: const ['assets/images/home/bg_health_overview.jpg'],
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
    required this.steps,
    required this.user,
  });

  final HealthRepository health;
  final StepTracker steps;
  final User? user;

  HealthLevel _levelOf(HealthMetricType type) {
    final latest = health.latestOf(type);
    if (latest == null) return HealthLevel.unknown;
    return HealthAssessor.assess(latest).level;
  }

  @override
  Widget build(BuildContext context) {
    final bmiLevel = HealthAssessor.bmi(user?.bmi ?? 0).level;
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
        HealthHeroCard(
          items: [
            HealthHeroItem('BMI', bmiLevel),
            HealthHeroItem('Huyết áp', _levelOf(HealthMetricType.bloodPressure)),
            HealthHeroItem('Nhịp tim', _levelOf(HealthMetricType.heartRate)),
            HealthHeroItem(
              'Đường huyết',
              _levelOf(HealthMetricType.bloodGlucose),
            ),
            HealthHeroItem('Giấc ngủ', _levelOf(HealthMetricType.sleep)),
          ],
        ),
        const SizedBox(height: 14),
        const SmartHealthCheckinCard(),
        const SizedBox(height: 14),
        StepsCard(tracker: steps, health: health, user: user),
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
  static const _rangeOptions = [7, 30, 90];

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
        SegmentedButton<int>(
          showSelectedIcon: false,
          style: ButtonStyle(
            backgroundColor: WidgetStateProperty.resolveWith(
              (states) => states.contains(WidgetState.selected)
                  ? AppTheme.primary
                  : Colors.white,
            ),
            foregroundColor: WidgetStateProperty.resolveWith(
              (states) => states.contains(WidgetState.selected)
                  ? Colors.white
                  : AppTheme.textPrimary,
            ),
            side: WidgetStateProperty.all(
              const BorderSide(color: AppTheme.primary),
            ),
          ),
          segments: [
            for (final days in _rangeOptions)
              ButtonSegment<int>(value: days, label: Text('$days ngày')),
          ],
          selected: {_days},
          onSelectionChanged: (selection) =>
              setState(() => _days = selection.first),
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

    final lines = [
      _ChartLine([for (final m in series) m.value], _colorOf(type)),
      if (isPressure)
        _ChartLine(
          [for (final m in series) m.valueSecondary!],
          AppTheme.blue,
        ),
    ];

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
          SizedBox(
            height: 150,
            child: CustomPaint(
              size: Size.infinite,
              painter: _ChartPainter(
                times: [for (final m in series) m.recordedAt],
                lines: lines,
                band: HealthAssessor.normalRange(type, heightCm: heightCm),
                digits: digits,
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Vùng xanh là khoảng bình thường tham khảo.',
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

class _ChartLine {
  const _ChartLine(this.values, this.color);

  final List<double> values;
  final Color color;
}

class _ChartPainter extends CustomPainter {
  _ChartPainter({
    required this.times,
    required this.lines,
    required this.band,
    required this.digits,
  });

  final List<DateTime> times;
  final List<_ChartLine> lines;
  final NormalRange? band;
  final int digits;

  static const double _left = 36;
  static const double _right = 10;
  static const double _top = 6;
  static const double _bottom = 6;

  TextPainter _text(String text, double fontSize, Color color) {
    return TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(fontSize: fontSize, color: color),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (times.isEmpty || lines.isEmpty) return;

    final plot = Rect.fromLTRB(
      _left,
      _top,
      size.width - _right,
      size.height - _bottom,
    );

    final all = [for (final line in lines) ...line.values];
    if (all.isEmpty) return;
    var minValue = all.reduce((a, b) => a < b ? a : b);
    var maxValue = all.reduce((a, b) => a > b ? a : b);
    if (maxValue - minValue < 1) {
      minValue -= 0.5;
      maxValue += 0.5;
    } else {
      final pad = (maxValue - minValue) * 0.18;
      minValue -= pad;
      maxValue += pad;
    }

    double yOf(double v) =>
        plot.bottom - (v - minValue) / (maxValue - minValue) * plot.height;

    final start = times.first;
    final span = times.last.difference(start).inMinutes;
    final single = times.length == 1 || span <= 0;
    double xOf(int i) {
      if (single) return plot.center.dx;
      return plot.left +
          times[i].difference(start).inMinutes / span * plot.width;
    }

    final grid = Paint()
      ..color = AppTheme.textSecondary.withValues(alpha: 0.12)
      ..strokeWidth = 1;
    for (var i = 0; i <= 3; i++) {
      final y = plot.top + plot.height * i / 3;
      canvas.drawLine(Offset(plot.left, y), Offset(plot.right, y), grid);
      final value = maxValue - (maxValue - minValue) * i / 3;
      final label = _text(
        value.toStringAsFixed(digits),
        9,
        AppTheme.textSecondary,
      );
      label.paint(
        canvas,
        Offset(plot.left - 5 - label.width, y - label.height / 2),
      );
    }

    final range = band;
    if (range != null) {
      final top = range.max == null
          ? plot.top
          : yOf(range.max!).clamp(plot.top, plot.bottom).toDouble();
      final bottom = range.min == null
          ? plot.bottom
          : yOf(range.min!).clamp(plot.top, plot.bottom).toDouble();
      if (bottom - top > 1) {
        canvas.drawRect(
          Rect.fromLTRB(plot.left, top, plot.right, bottom),
          Paint()..color = AppTheme.primary.withValues(alpha: 0.09),
        );
      }
    }

    for (final line in lines) {
      final points = [
        for (var i = 0; i < line.values.length; i++)
          Offset(xOf(i), yOf(line.values[i])),
      ];
      if (points.length > 1) {
        final path = Path()..moveTo(points.first.dx, points.first.dy);
        for (final p in points.skip(1)) {
          path.lineTo(p.dx, p.dy);
        }
        canvas.drawPath(
          path,
          Paint()
            ..color = line.color
            ..strokeWidth = 2.3
            ..style = PaintingStyle.stroke
            ..strokeCap = StrokeCap.round,
        );
      }
      for (final p in points) {
        canvas.drawCircle(p, 3.6, Paint()..color = line.color);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _ChartPainter oldDelegate) => true;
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
