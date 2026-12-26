import 'package:flutter/material.dart';
import 'package:flutter/services.dart'
    show HapticFeedback, SystemUiOverlayStyle;
import 'package:flutter/foundation.dart' show ValueListenable;

import '../data/app_scope.dart';
import '../data/auth_repository.dart';
import '../data/auth_scope.dart';
import '../data/health_repository.dart';
import '../design_system/design_system.dart';
import '../models/health_metric.dart';
import '../models/user.dart';
import '../theme/app_theme.dart';
import '../utils/health_analyzer.dart';
import '../utils/health_assessor.dart';
import '../utils/health_validator.dart';
import '../utils/series_summary.dart';
import '../widgets/error_banner.dart';
import '../widgets/health_dashboard/bmi_calculator_sheet.dart';
import '../widgets/health_dashboard/health_daily_activity_card.dart';
import '../widgets/health_dashboard/health_history_tab.dart';
import '../widgets/health_dashboard/health_score_dashboard_card.dart';
import '../widgets/health_dashboard/interactive_metric_chart.dart';
import '../widgets/health_form_fields.dart';
import '../widgets/health_hero_card.dart';
import '../widgets/health_insight_card.dart';
import '../widgets/health_visuals.dart';
import '../widgets/health_smart_tools.dart';
import '../widgets/health_insights_cards.dart';
import '../widgets/home_dashboard/body_composition_estimator.dart';
import '../services/voice_input.dart';
import '../utils/voice_metric_parser.dart';
import '../widgets/screen_backdrop.dart';
import '../widgets/smart_health_checkin_card.dart';
import '../services/audio_service.dart';
import 'health_report_sheet.dart';
import 'health_standardized_screen.dart';

/// Màn hình theo dõi Sức khỏe với 4 tab:
/// 1. Tổng quan (Chỉ số & Cảnh báo)
/// 2. Lịch (Xem nhật ký ghi nhận theo lịch tháng)
/// 3. Chỉ số (Biểu đồ xu hướng)
/// 4. Lịch sử (Danh sách bản ghi)
class HealthScreen extends StatefulWidget {
  const HealthScreen({super.key});

  @override
  State<HealthScreen> createState() => _HealthScreenState();
}

/// Yêu cầu mở tab Chỉ số ở một loại chỉ số. Không định nghĩa `==` nên mỗi
/// yêu cầu mới luôn được coi là khác yêu cầu trước, kể cả cùng một loại.
class _ChartRequest {
  const _ChartRequest(this.type);

  final HealthMetricType type;
}

class _HealthScreenState extends State<HealthScreen> {
  final ValueNotifier<_ChartRequest> _chartRequest = ValueNotifier(
    const _ChartRequest(HealthMetricType.weight),
  );

  @override
  void dispose() {
    _chartRequest.dispose();
    super.dispose();
  }

  /// Bấm thẻ ở Tổng quan: chuyển sang tab Chỉ số và chọn đúng loại chỉ số.
  void _openChart(BuildContext context, HealthMetricType type) {
    HapticFeedback.selectionClick();
    _chartRequest.value = _ChartRequest(type);
    DefaultTabController.maybeOf(context)?.animateTo(2);
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final user = AuthScope.of(context, listen: false).currentUser;

    return DefaultTabController(
      length: 4,
      child: ScreenBackdrop(
        // Ảnh nền quản lý tập trung qua HFAssets, phủ lớp Deep Forest Emerald đồng bộ.
        assets: HFAssets.healthTabBackdrops,
        fallbackColor: HFColors.deepEmerald,
        overlayColors: const [Color(0xAD064833), Color(0xD6081C15)],
        child: Scaffold(
          backgroundColor: Colors.transparent,
          appBar: AppBar(
            centerTitle: false,
            backgroundColor: Colors.transparent,
            foregroundColor: Colors.white,
            surfaceTintColor: Colors.transparent,
            scrolledUnderElevation: 0,
            systemOverlayStyle: SystemUiOverlayStyle.light,
            title: const Text(
              'Sức khỏe',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
            actions: [

              IconButton(
                tooltip: 'Đánh giá theo chuẩn y khoa',
                icon: const Icon(
                  Icons.fact_check_outlined,
                  color: Colors.white,
                ),
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => HealthStandardizedScreen(
                        metrics: app.health.metrics,
                      ),
                    ),
                  );
                },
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
            bottom: PreferredSize(
              preferredSize: const Size.fromHeight(52),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                child: TabBar(
                  dividerColor: Colors.transparent,
                  labelPadding: const EdgeInsets.symmetric(horizontal: 4),
                  labelColor: Colors.white,
                  unselectedLabelColor: Colors.white70,
                  indicatorSize: TabBarIndicatorSize.tab,
                  indicatorPadding: const EdgeInsets.symmetric(vertical: 4),
                  indicator: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.22),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  labelStyle: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                  ),
                  unselectedLabelStyle: const TextStyle(fontSize: 13),
                  tabs: const [
                    Tab(child: _TabLabel('Tổng quan')),
                    Tab(child: _TabLabel('Lịch')),
                    Tab(child: _TabLabel('Chỉ số')),
                    Tab(child: _TabLabel('Lịch sử')),
                  ],
                ),
              ),
            ),
          ),
          body: ListenableBuilder(
            listenable: app.health,
            builder: (context, _) {
              if (app.health.isLoading) {
                return const HealthSkeleton();
              }

              return TabBarView(
                children: [
                  _OverviewTab(
                    health: app.health,
                    user: user,
                    onOpenMetric: (type) => _openChart(context, type),
                  ),
                  _CalendarTab(health: app.health, user: user),
                  _ChartTab(
                    health: app.health,
                    user: user,
                    request: _chartRequest,
                  ),
                  HealthHistoryTab(
                    health: app.health,
                    user: user,
                    metricColor: _metricColor,
                    metricIcon: _HistoryTab._iconFor,
                    onAddMetric: () => _AddMetricButton.openDialog(
                      context,
                      health: app.health,
                      user: user,
                    ),
                    onEditMetric: (metric) => _HistoryTab._showEditDialogStatic(
                      context,
                      health: app.health,
                      metric: metric,
                    ),
                    onDeleteMetric: (metric) =>
                        _HistoryTab._confirmDeleteStatic(
                      context,
                      health: app.health,
                      user: user,
                      metric: metric,
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

/// Nhãn tab một dòng, tự thu nhỏ để không bao giờ bị cắt chữ.
class _TabLabel extends StatelessWidget {
  const _TabLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(text, maxLines: 1, softWrap: false),
    );
  }
}

/// Đưa cân nặng trong hồ sơ về đúng lần cân MỚI NHẤT theo thời gian.
Future<void> _syncProfileWeight(
  AuthRepository auth,
  HealthRepository health,
) async {
  final latest = health.latestOf(HealthMetricType.weight);
  if (latest == null) return;
  // HealthRepository đã tự ghi/sửa/xóa bản ghi cân nặng & BMI dẫn xuất nên
  // tắt syncToHealthStore để tránh nhân đôi bản ghi metric-weight-* thừa.
  await auth.updateProfile(weightKg: latest.value, syncToHealthStore: false);
}

Color _levelColor(HealthLevel level) {
  switch (level) {
    case HealthLevel.normal:
      return HFColors.primary;
    case HealthLevel.caution:
      return HFColors.warning;
    case HealthLevel.alert:
      return HFColors.danger;
    case HealthLevel.unknown:
      return HFColors.textSecondary;
  }
}

Color _metricColor(HealthMetricType type) {
  switch (type) {
    case HealthMetricType.weight:
      return HFColors.activity;
    case HealthMetricType.bloodPressure:
      return HFColors.heart;
    case HealthMetricType.heartRate:
      return HFColors.calorie;
    case HealthMetricType.bloodGlucose:
      return HFColors.relaxation;
    case HealthMetricType.sleep:
      return HFColors.hydration;
    case HealthMetricType.steps:
    case HealthMetricType.bmi:
      return HFColors.health;
  }
}

int _fractionDigitsOf(HealthMetricType type) {
  switch (type) {
    case HealthMetricType.weight:
    case HealthMetricType.sleep:
    case HealthMetricType.bmi:
      return 1;
    case HealthMetricType.bloodPressure:
    case HealthMetricType.heartRate:
    case HealthMetricType.bloodGlucose:
    case HealthMetricType.steps:
      return 0;
  }
}

/// Hình vẽ nhỏ ở đáy mỗi thẻ chỉ số.
enum _MetricViz {
  /// Đường xu hướng mini.
  line,

  /// 7 cột theo đêm (giấc ngủ).
  bars,

  /// Đường điện tim minh họa (nhịp tim).
  ecg,
}

/// Dữ liệu một thẻ chỉ số ở tab Tổng quan.
class _MetricData {
  final HealthMetricType type;
  final String title;
  final String value;
  final String note;
  final Color noteColor;
  final HealthLevel level;
  final bool assessed;
  final IconData icon;
  final Color color;
  final Color background;

  /// Tối đa 7 giá trị gần nhất (cũ trước, mới sau) cho hình vẽ ở đáy thẻ.
  final List<double> series;
  final _MetricViz viz;
  final String updatedText;

  const _MetricData({
    required this.type,
    required this.title,
    required this.value,
    required this.note,
    required this.noteColor,
    required this.level,
    required this.icon,
    required this.color,
    required this.background,
    this.series = const [],
    this.viz = _MetricViz.line,
    this.assessed = true,
    this.updatedText = 'Chưa có bản ghi',
  });

  /// 2 = cảnh báo, 1 = lưu ý, 0 = còn lại. Dùng để chọn thẻ nổi bật.
  int get severity {
    switch (level) {
      case HealthLevel.alert:
        return 2;
      case HealthLevel.caution:
        return 1;
      case HealthLevel.normal:
      case HealthLevel.unknown:
        return 0;
    }
  }
}

/// Tab 1: Tổng quan chỉ số & Lời khuyên
class _OverviewTab extends StatelessWidget {
  final HealthRepository health;
  final User? user;

  /// Gọi khi bấm một thẻ chỉ số, để mở biểu đồ của chỉ số đó.
  final void Function(HealthMetricType type) onOpenMetric;

  const _OverviewTab({
    required this.health,
    required this.user,
    required this.onOpenMetric,
  });

  HealthStatus _statusOf(HealthMetricType type) {
    final latest = health.latestOf(type);
    if (latest == null) return HealthStatus.noData;
    return HealthAssessor.assess(latest);
  }

  /// Tối đa 7 giá trị gần nhất của một chỉ số (cũ trước, mới sau). Nếu 30
  /// ngày qua không có bản ghi nào mà vẫn có bản ghi cũ hơn thì lấy bản ghi đó.
  List<double> _sparkOf(HealthMetricType type) {
    var records = health.seriesOf(type, days: 30);
    if (records.isEmpty) {
      final latest = health.latestOf(type);
      if (latest == null) return const [];
      records = [latest];
    }
    final values = [for (final m in records) m.value];
    return values.length > 7 ? values.sublist(values.length - 7) : values;
  }

  @override
  Widget build(BuildContext context) {
    final weightTrend = health.trendOf(HealthMetricType.weight);
    final bmi = user?.bmi ?? 0;
    final bmiStatus = HealthAssessor.bmi(bmi);
    final pressure = _statusOf(HealthMetricType.bloodPressure);
    final heartRate = _statusOf(HealthMetricType.heartRate);
    final glucose = _statusOf(HealthMetricType.bloodGlucose);
    final sleep = _statusOf(HealthMetricType.sleep);

    final insights = HealthAnalyzer.analyze(health.metrics, user?.heightCm);

    String updatedLabel(HealthMetricType type) {
      final latest = health.latestOf(type);
      if (latest == null) return 'Chưa có bản ghi';
      final d = latest.recordedAt;
      String two(int n) => n.toString().padLeft(2, '0');
      return 'Cập nhật: ${two(d.day)}/${two(d.month)} ${two(d.hour)}:${two(d.minute)}';
    }

    final cards = <_MetricData>[
      _MetricData(
        type: HealthMetricType.weight,
        title: 'Cân nặng',
        value: health.displayOf(HealthMetricType.weight),
        note: weightTrend.display,
        noteColor: weightTrend.isDecrease
            ? HFColors.primary
            : HFColors.textSecondary,
        level: HealthLevel.unknown,
        // Cân nặng chỉ có xu hướng, không có ngưỡng đánh giá riêng.
        assessed: false,
        series: _sparkOf(HealthMetricType.weight),
        icon: Icons.monitor_weight_outlined,
        color: HFColors.activity,
        background: HFColors.activityTint,
        updatedText: updatedLabel(HealthMetricType.weight),
      ),
      _MetricData(
        type: HealthMetricType.bmi,
        title: 'BMI',
        value: bmi <= 0 ? '--' : bmi.toStringAsFixed(1),
        note: bmiStatus.label,
        noteColor: _levelColor(bmiStatus.level),
        level: bmiStatus.level,
        series: _sparkOf(HealthMetricType.bmi),
        icon: Icons.accessibility_new_rounded,
        color: HFColors.health,
        background: HFColors.healthTint,
        updatedText: updatedLabel(HealthMetricType.weight),
      ),
      _MetricData(
        type: HealthMetricType.bloodPressure,
        title: 'Huyết áp',
        value: health.displayOf(HealthMetricType.bloodPressure),
        note: pressure.label,
        noteColor: _levelColor(pressure.level),
        level: pressure.level,
        series: _sparkOf(HealthMetricType.bloodPressure),
        icon: Icons.favorite_outline_rounded,
        color: HFColors.heart,
        background: HFColors.heartTint,
        updatedText: updatedLabel(HealthMetricType.bloodPressure),
      ),
      _MetricData(
        type: HealthMetricType.heartRate,
        title: 'Nhịp tim',
        value: health.displayOf(HealthMetricType.heartRate),
        note: heartRate.label,
        noteColor: _levelColor(heartRate.level),
        level: heartRate.level,
        series: _sparkOf(HealthMetricType.heartRate),
        viz: _MetricViz.ecg,
        icon: Icons.monitor_heart_outlined,
        color: HFColors.calorie,
        background: HFColors.calorieTint,
        updatedText: updatedLabel(HealthMetricType.heartRate),
      ),
      _MetricData(
        type: HealthMetricType.bloodGlucose,
        title: 'Đường huyết',
        value: health.displayOf(HealthMetricType.bloodGlucose),
        note: glucose.label,
        noteColor: _levelColor(glucose.level),
        level: glucose.level,
        series: _sparkOf(HealthMetricType.bloodGlucose),
        icon: Icons.bloodtype_outlined,
        color: HFColors.relaxation,
        background: HFColors.relaxationTint,
        updatedText: updatedLabel(HealthMetricType.bloodGlucose),
      ),
      _MetricData(
        type: HealthMetricType.sleep,
        title: 'Giấc ngủ',
        value: health.displayOf(HealthMetricType.sleep),
        note: sleep.label,
        noteColor: _levelColor(sleep.level),
        level: sleep.level,
        series: _sparkOf(HealthMetricType.sleep),
        viz: _MetricViz.bars,
        icon: Icons.bedtime_outlined,
        color: HFColors.hydration,
        background: HFColors.hydrationTint,
        updatedText: updatedLabel(HealthMetricType.sleep),
      ),
    ];

    // Thẻ nổi bật: chỉ số nghiêm trọng nhất (cảnh báo trước, rồi lưu ý). Khi
    // mọi chỉ số đều ổn thì không có thẻ nào nổi bật, giữ lưới đều nhau.
    _MetricData? featured;
    for (final card in cards) {
      if (card.severity > (featured?.severity ?? 0)) featured = card;
    }
    // Bản final để dùng được (và promote null) bên trong hàm onTap.
    final topCard = featured;
    final rest = [
      for (final card in cards)
        if (!identical(card, topCard)) card,
    ];
    final app = AppScope.of(context);

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
      children: [
        HealthScoreDashboardCard(
          health: health,
          nutrition: app.nutrition,
          workout: app.workout,
          steps: app.steps,
          user: user,
          onSelectMetric: (type) => _AddMetricButton.openDialog(
            context,
            health: health,
            user: user,
            initialType: type,
          ),
        ),
        const SizedBox(height: 14),
        _BodyCompositionSummaryCard(health: health, user: user),
        const SizedBox(height: 14),
        PersonalAlertsCard(health: health),
        SmartHealthCheckinCard(
          onLogMetric: (type) => _AddMetricButton.openDialog(
            context,
            health: health,
            user: user,
            initialType: type,
          ),
        ),
        const SizedBox(height: 16),
        HealthDailyActivityCard(
          tracker: app.steps,
          health: health,
          workout: app.workout,
          user: user,
        ),
        const SizedBox(height: 20),
        const Padding(
          padding: EdgeInsets.only(left: 4, bottom: 12),
          child: Text(
            'Công cụ thông minh',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
        ),
        HealthSmartTools(
          onLogSleep: () => _AddMetricButton.openDialog(
            context,
            health: health,
            user: user,
            initialType: HealthMetricType.sleep,
          ),
        ),
        const SizedBox(height: 20),
        HealthProgressSection(
          health: health,
          tracker: AppScope.of(context).steps,
          user: user,
        ),
        const SizedBox(height: 20),
        if (topCard != null) ...[
          _MetricCard(
            data: topCard,
            wide: true,
            onTap: () => onOpenMetric(topCard.type),
          ),
          const SizedBox(height: 12),
        ],
        GridView.count(
          crossAxisCount: MediaQuery.sizeOf(context).width >= 700 ? 3 : 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
          childAspectRatio: MediaQuery.sizeOf(context).width >= 600 ? 1.45 : 1.0,
          children: [
            for (final card in rest)
              _MetricCard(data: card, onTap: () => onOpenMetric(card.type)),
          ],
        ),
        const SizedBox(height: 20),
        _AddMetricButton(health: health, user: user),

        const SizedBox(height: 24),
        const Padding(
          padding: EdgeInsets.only(left: 4, bottom: 12),
          child: Text(
            'Lời khuyên & Cảnh báo Sức khỏe',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              // Nằm trực tiếp trên nền ảnh tối nên dùng chữ trắng.
              color: Colors.white,
            ),
          ),
        ),
        for (final insight in insights)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: HealthInsightCard(insight: insight),
          ),
      ],
    );
  }
}

/// Thẻ tóm tắt thành phần cơ thể thực tế (Cân nặng · BMI · % Mỡ · % Cơ)
/// đồng bộ Design System Emerald Glassmorphism với Trang chủ.
class _BodyCompositionSummaryCard extends StatelessWidget {
  const _BodyCompositionSummaryCard({
    required this.health,
    required this.user,
  });

  final HealthRepository health;
  final User? user;

  @override
  Widget build(BuildContext context) {
    final comp = BodyCompositionSnapshot.fromData(user: user, health: health);
    final items = [
      (
        icon: HFIcons.weight,
        color: HFColors.activity,
        label: 'Cân nặng',
        value: comp.weightKg != null
            ? '${comp.weightKg!.toStringAsFixed(1)} kg'
            : '--',
      ),
      (
        icon: HFIcons.bmi,
        color: HFColors.health,
        label: 'BMI',
        value: comp.bmi != null ? comp.bmi!.toStringAsFixed(1) : '--',
      ),
      (
        icon: HFIcons.bodyFat,
        color: HFColors.fat,
        label: 'Mỡ cơ thể',
        value: comp.estimatedBodyFatPct != null
            ? '${comp.estimatedBodyFatPct!.toStringAsFixed(1)}%'
            : '--',
      ),
      (
        icon: HFIcons.muscle,
        color: HFColors.proteinBright,
        label: 'Cơ bắp',
        value: comp.estimatedMusclePct != null
            ? '${comp.estimatedMusclePct!.toStringAsFixed(1)}%'
            : '--',
      ),
    ];

    return HFGlassCard(
      radius: HFRadius.lg,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      child: Row(
        children: [
          for (var i = 0; i < items.length; i++) ...[
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 30,
                    height: 30,
                    decoration: BoxDecoration(
                      color: items[i].color.withValues(
                            alpha: HFColors.isDark(context) ? 0.20 : 0.13,
                          ),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(items[i].icon, size: 16, color: items[i].color),
                  ),
                  const SizedBox(height: 6),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      items[i].value,
                      style: HFTypography.numericSmall(context).copyWith(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    items[i].label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: HFTypography.caption(context).copyWith(fontSize: 10.5),
                  ),
                ],
              ),
            ),
            if (i < items.length - 1)
              Container(
                width: 1,
                height: 38,
                color: HFColors.borderOf(context),
              ),
          ],
        ],
      ),
    );
  }
}

/// Tab 2: Lịch theo dõi sức khỏe trực quan theo tháng
class _CalendarTab extends StatefulWidget {
  final HealthRepository health;
  final User? user;

  const _CalendarTab({required this.health, required this.user});

  @override
  State<_CalendarTab> createState() => _CalendarTabState();
}

class _CalendarTabState extends State<_CalendarTab> {
  late DateTime _focusedMonth;
  late DateTime _selectedDay;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _focusedMonth = DateTime(now.year, now.month, 1);
    _selectedDay = DateTime(now.year, now.month, now.day);
  }

  void _previousMonth() {
    setState(() {
      _focusedMonth = DateTime(_focusedMonth.year, _focusedMonth.month - 1, 1);
    });
  }

  void _nextMonth() {
    setState(() {
      _focusedMonth = DateTime(_focusedMonth.year, _focusedMonth.month + 1, 1);
    });
  }

  bool _isSameDay(DateTime a, DateTime b) {
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final daysInMonth = DateTime(
      _focusedMonth.year,
      _focusedMonth.month + 1,
      0,
    ).day;
    final firstWeekday = DateTime(
      _focusedMonth.year,
      _focusedMonth.month,
      1,
    ).weekday; // 1 = Th 2, 7 = CN

    // Gom nhóm bản ghi theo ngày trong tháng đang xem
    final metricsByDay = <int, List<HealthMetric>>{};
    for (final metric in widget.health.metrics) {
      if (metric.type.isDerived) continue;
      final d = metric.recordedAt;
      if (d.year == _focusedMonth.year && d.month == _focusedMonth.month) {
        metricsByDay.putIfAbsent(d.day, () => []).add(metric);
      }
    }

    // Gom nhóm buổi tập theo ngày trong tháng đang xem (liên thông module Tập luyện)
    final app = AppScope.of(context);
    final workoutsByDay = <int, int>{};
    for (final log in app.workout.allLogs) {
      final d = log.completedAt;
      if (d.year == _focusedMonth.year && d.month == _focusedMonth.month) {
        workoutsByDay[d.day] = (workoutsByDay[d.day] ?? 0) + 1;
      }
    }

    // Các bản ghi của ngày đang chọn
    final selectedMetrics = widget.health.metrics.where((m) {
      if (m.type.isDerived) return false;
      return _isSameDay(m.recordedAt, _selectedDay);
    }).toList();

    final selectedWorkouts = app.workout.allLogs
        .where((l) => _isSameDay(l.completedAt, _selectedDay))
        .toList();

    const weekDays = ['Th 2', 'Th 3', 'Th 4', 'Th 5', 'Th 6', 'Th 7', 'CN'];

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 26),
      children: [
        // Khối Calendar View
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppTheme.surfaceOf(context),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Column(
            children: [
              // Thanh chuyển Tháng/Năm
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Tháng ${_focusedMonth.month} ${_focusedMonth.year}',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.textPrimaryOf(context),
                    ),
                  ),
                  Row(
                    children: [
                      IconButton(
                        icon: const Icon(Icons.chevron_left_rounded),
                        onPressed: _previousMonth,
                      ),
                      IconButton(
                        icon: const Icon(Icons.chevron_right_rounded),
                        onPressed: _nextMonth,
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 12),
              // Tiêu đề các thứ trong tuần
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: weekDays.map((day) {
                  final isWeekend = day == 'Th 7' || day == 'CN';
                  return Expanded(
                    child: Center(
                      child: Text(
                        day,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: isWeekend
                              ? AppTheme.danger
                              : AppTheme.textSecondary,
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 10),
              // Lưới các ngày trong tháng
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: (firstWeekday - 1) + daysInMonth,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 7,
                  mainAxisSpacing: 6,
                  crossAxisSpacing: 6,
                ),
                itemBuilder: (context, index) {
                  if (index < firstWeekday - 1) {
                    return const SizedBox.shrink();
                  }

                  final dayNum = index - (firstWeekday - 1) + 1;
                  final cellDate = DateTime(
                    _focusedMonth.year,
                    _focusedMonth.month,
                    dayNum,
                  );
                  final isSelected = _isSameDay(cellDate, _selectedDay);
                  final isToday = _isSameDay(cellDate, now);
                  final hasData = metricsByDay.containsKey(dayNum);
                  final hasWorkout = workoutsByDay.containsKey(dayNum);

                  return InkWell(
                    onTap: () => setState(() => _selectedDay = cellDate),
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      decoration: BoxDecoration(
                        color: isSelected
                            ? HFColors.primary
                            : (isToday
                                  ? HFColors.mint
                                  : Colors.transparent),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            '$dayNum',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: isSelected || isToday
                                  ? FontWeight.bold
                                  : FontWeight.normal,
                              color: isSelected
                                  ? Colors.white
                                  : (isToday
                                        ? HFColors.primary
                                        : AppTheme.textPrimaryOf(context)),
                            ),
                          ),
                          const SizedBox(height: 3),
                          // Chấm nhỏ báo có dữ liệu sức khỏe (xanh) / tập luyện (cam)
                          if (hasData || hasWorkout)
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (hasData)
                                  Container(
                                    width: 5,
                                    height: 5,
                                    decoration: BoxDecoration(
                                      color: isSelected
                                          ? Colors.white
                                          : HFColors.primary,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                if (hasData && hasWorkout)
                                  const SizedBox(width: 3),
                                if (hasWorkout)
                                  Container(
                                    width: 5,
                                    height: 5,
                                    decoration: BoxDecoration(
                                      color: isSelected
                                          ? const Color(0xFFFDE68A)
                                          : HFColors.calorie,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                              ],
                            )
                          else
                            const SizedBox(height: 5),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),

        // Danh sách chỉ số của ngày đang chọn
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Ghi nhận ngày ${_selectedDay.day}/${_selectedDay.month}/${_selectedDay.year}',
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
            if (_isSameDay(_selectedDay, now))
              const Text(
                'Hôm nay',
                style: TextStyle(
                  fontSize: 12,
                  color: Color(0xFF8EE3B5),
                  fontWeight: FontWeight.w600,
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),

        if (selectedMetrics.isEmpty)
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: AppTheme.surface,
              borderRadius: BorderRadius.circular(16),
            ),
            child: const Center(
              child: Text(
                'Không có chỉ số sức khỏe nào được ghi nhận trong ngày này.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: AppTheme.textSecondary),
              ),
            ),
          )
        else
          for (final metric in selectedMetrics)
            _HistoryRow(
              icon: _HistoryTab._iconFor(metric.type),
              title: metric.type.label,
              date: _HistoryTab._formatDateTime(metric.recordedAt),
              note: metric.note,
              sourceLabel: metric.sourceLabel,
              value: metric.displayValue,
              color: _metricColor(metric.type),
              onEdit: widget.user == null
                  ? null
                  : () => _HistoryTab._showEditDialogStatic(
                        context,
                        health: widget.health,
                        metric: metric,
                      ),
              onDelete: widget.user == null
                  ? null
                  : () => _HistoryTab._confirmDeleteStatic(
                        context,
                        health: widget.health,
                        user: widget.user,
                        metric: metric,
                      ),
            ),
        const SizedBox(height: 14),
        // Thẻ Hoạt động & Lịch trình trong ngày (Tập luyện · Ngủ · Nhắc đo)
        HFElevatedCard(
          radius: HFRadius.md,
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Hoạt động & Lịch trình ngày ${_selectedDay.day}/${_selectedDay.month}',
                style: HFTypography.subheading(context).copyWith(fontSize: 14),
              ),
              const SizedBox(height: 8),
              if (selectedWorkouts.isEmpty)
                Text(
                  'Chưa có buổi tập nào được ghi nhận trong ngày này.',
                  style: HFTypography.caption(context),
                )
              else
                for (final w in selectedWorkouts)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.fitness_center_rounded,
                          size: 16,
                          color: HFColors.calorie,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            w.workoutName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: HFTypography.bodyMedium(context)
                                .copyWith(fontSize: 13),
                          ),
                        ),
                        Text(
                          '${w.minutes}p · ${w.caloriesBurned} kcal',
                          style: HFTypography.caption(
                            context,
                            color: HFColors.primaryOf(context),
                          ).copyWith(fontWeight: FontWeight.w700),
                        ),
                      ],
                    ),
                  ),
              if (_isSameDay(_selectedDay, now)) ...[
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    Chip(
                      avatar: const Icon(
                        Icons.water_drop_rounded,
                        size: 15,
                        color: HFColors.hydrationDeep,
                      ),
                      label: Text(
                        'Nước: ${app.nutrition.waterMl} ml',
                        style: const TextStyle(fontSize: 11.5),
                      ),
                      visualDensity: VisualDensity.compact,
                    ),
                    Chip(
                      avatar: const Icon(
                        Icons.local_fire_department_rounded,
                        size: 15,
                        color: HFColors.calorie,
                      ),
                      label: Text(
                        'Nạp: ${app.nutrition.summary.calories} kcal',
                        style: const TextStyle(fontSize: 11.5),
                      ),
                      visualDensity: VisualDensity.compact,
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// Tab 3: Biểu đồ xu hướng
class _ChartTab extends StatefulWidget {
  final HealthRepository health;
  final User? user;

  /// Yêu cầu chọn loại chỉ số từ bên ngoài (bấm thẻ ở tab Tổng quan).
  final ValueListenable<_ChartRequest> request;

  const _ChartTab({
    required this.health,
    required this.user,
    required this.request,
  });

  @override
  State<_ChartTab> createState() => _ChartTabState();
}

class _ChartTabState extends State<_ChartTab> {
  static const _rangeOptions = <(int days, String label)>[
    (7, '7 ngày'),
    (30, '30 ngày'),
    (90, '3 tháng'),
    (180, '6 tháng'),
    (365, '1 năm'),
  ];

  late HealthMetricType _type;
  bool _showHeight = false;
  int _days = 30;

  @override
  void initState() {
    super.initState();
    _type = widget.request.value.type;
    widget.request.addListener(_onRequest);
  }

  void _onRequest() {
    if (!mounted) return;
    setState(() {
      _showHeight = false;
      _type = widget.request.value.type;
    });
  }

  @override
  void dispose() {
    widget.request.removeListener(_onRequest);
    super.dispose();
  }

  Future<void> _editHeightDialog() async {
    final auth = AuthScope.of(context, listen: false);
    final user = auth.currentUser;
    if (user == null) return;
    final ctrl = TextEditingController(
      text: user.heightCm > 0 ? user.heightCm.toStringAsFixed(0) : '',
    );
    String? err;
    await showDialog<void>(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: const Text('Cập nhật chiều cao'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (err != null) ...[
                ErrorBanner(message: err!),
                const SizedBox(height: 10),
              ],
              TextField(
                controller: ctrl,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Chiều cao',
                  suffixText: 'cm',
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogCtx).pop(),
              child: const Text('Hủy'),
            ),
            ElevatedButton(
              onPressed: () async {
                final val = HealthValidator.parseNumber(ctrl.text);
                if (val == null || val < 100 || val > 250) {
                  setD(() => err = 'Chiều cao cần nằm trong khoảng 100–250 cm.');
                  return;
                }
                await auth.updateProfile(heightCm: val);
                await widget.health.recalculateAllBmi(user.id, heightCm: val);
                if (dialogCtx.mounted) Navigator.of(dialogCtx).pop();
              },
              child: const Text('Lưu'),
            ),
          ],
        ),
      ),
    ).whenComplete(ctrl.dispose);
  }

  Widget _buildHeightCard() {
    final user = AuthScope.of(context).currentUser;
    final h = user?.heightCm ?? 0;
    final normalWeight = h > 0
        ? HealthAssessor.normalRange(HealthMetricType.weight, heightCm: h)
        : null;
    final bmi = user?.bmi ?? 0;
    final bmiStatus = HealthAssessor.bmi(bmi);
    return HFElevatedCard(
      radius: HFRadius.lg,
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: HFColors.mint,
                  borderRadius: HFRadius.small,
                ),
                child: const Icon(
                  Icons.height_rounded,
                  color: HFColors.primary,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Chiều cao (Hồ sơ cá nhân)',
                        style: HFTypography.subheading(context)),
                    Text(
                      h > 0 ? '${h.toStringAsFixed(1)} cm' : 'Chưa cập nhật',
                      style: HFTypography.numericLarge(
                        context,
                        color: HFColors.primaryOf(context),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (normalWeight != null)
            Text(
              'Cân nặng khuyến nghị theo BMI châu Á: '
              '${normalWeight.min!.toStringAsFixed(1)} – ${normalWeight.max!.toStringAsFixed(1)} kg.',
              style: HFTypography.bodyMedium(context),
            ),
          if (bmi > 0) ...[
            const SizedBox(height: 6),
            Text(
              'BMI hiện tại: ${bmi.toStringAsFixed(1)} (${bmiStatus.label})',
              style: HFTypography.caption(
                context,
                color: _levelColor(bmiStatus.level),
              ).copyWith(fontWeight: FontWeight.w700),
            ),
          ],
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: HFPrimaryButton(
                  label: 'Cập nhật chiều cao',
                  icon: Icons.edit_rounded,
                  onPressed: _editHeightDialog,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: HFSecondaryButton(
                  label: 'Tính BMI',
                  icon: Icons.calculate_rounded,
                  onPressed: () => showBmiCalculatorSheet(context),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isPressure = _type == HealthMetricType.bloodPressure;
    final digits = _fractionDigitsOf(_type);
    String fmt(double v) => v.toStringAsFixed(digits);

    var series = widget.health.seriesOf(_type, days: _days);
    if (isPressure) {
      series = series.where((m) => m.valueSecondary != null).toList();
    }

    final recentOfType = series.reversed.take(6).toList(growable: false);

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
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
                    selected: !_showHeight && _type == type,
                    showCheckmark: false,
                    backgroundColor: Colors.white,
                    selectedColor: HFColors.primary,
                    side: const BorderSide(color: HFColors.primary),
                    labelStyle: TextStyle(
                      fontSize: 13,
                      fontWeight: (!_showHeight && _type == type)
                          ? FontWeight.bold
                          : FontWeight.normal,
                      color: (!_showHeight && _type == type)
                          ? Colors.white
                          : HFColors.textPrimary,
                    ),
                    onSelected: (_) => setState(() {
                      _showHeight = false;
                      _type = type;
                    }),
                  ),
                ),
              ChoiceChip(
                label: const Text('Chiều cao'),
                selected: _showHeight,
                showCheckmark: false,
                backgroundColor: Colors.white,
                selectedColor: HFColors.primary,
                side: const BorderSide(color: HFColors.primary),
                labelStyle: TextStyle(
                  fontSize: 13,
                  fontWeight: _showHeight ? FontWeight.bold : FontWeight.normal,
                  color: _showHeight ? Colors.white : HFColors.textPrimary,
                ),
                onSelected: (_) => setState(() => _showHeight = true),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (_showHeight)
          _buildHeightCard()
        else ...[
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final opt in _rangeOptions)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      label: Text(opt.$2),
                      selected: _days == opt.$1,
                      showCheckmark: false,
                      backgroundColor: Colors.white.withValues(alpha: 0.92),
                      selectedColor: HFColors.primary,
                      side: BorderSide.none,
                      labelStyle: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: _days == opt.$1
                            ? Colors.white
                            : HFColors.textPrimary,
                      ),
                      onSelected: (_) => setState(() => _days = opt.$1),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          if (series.isEmpty)
            Container(
              padding: const EdgeInsets.all(28),
              decoration: BoxDecoration(
                color: HFColors.surfaceOf(context),
                borderRadius: HFRadius.large,
              ),
              child: Column(
                children: [
                  const HealthEmptyArt(size: 84, color: HFColors.primary),
                  const SizedBox(height: 10),
                  Text(
                    'Chưa có dữ liệu ${_type.label.toLowerCase()} '
                    'trong $_days ngày gần nhất.',
                    textAlign: TextAlign.center,
                    style: HFTypography.bodyMedium(context),
                  ),
                ],
              ),
            )
          else
            _buildChartCard(series, isPressure, fmt, digits),
          const SizedBox(height: 12),
          HFPrimaryButton(
            label: _type.isDerived
                ? 'Cập nhật cân nặng / BMI'
                : 'Thêm ${_type.label.toLowerCase()}',
            icon: Icons.add_rounded,
            expand: true,
            onPressed: () {
              if (_type.isDerived) {
                showBmiCalculatorSheet(context);
              } else {
                _AddMetricButton.openDialog(
                  context,
                  health: widget.health,
                  user: widget.user,
                  initialType: _type,
                );
              }
            },
          ),
          if (recentOfType.isNotEmpty) ...[
            const SizedBox(height: 16),
            const Text(
              'Lần ghi gần đây',
              style: TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 8),
            for (final metric in recentOfType)
              _HistoryRow(
                icon: _HistoryTab._iconFor(metric.type),
                title: metric.type.label,
                date: _HistoryTab._formatDateTime(metric.recordedAt),
                note: metric.note,
                sourceLabel: metric.sourceLabel,
                value: metric.displayValue,
                color: _metricColor(metric.type),
                onEdit: (widget.user == null || metric.type.isDerived)
                    ? null
                    : () => _HistoryTab._showEditDialogStatic(
                          context,
                          health: widget.health,
                          metric: metric,
                        ),
                onDelete: (widget.user == null || metric.type.isDerived)
                    ? null
                    : () => _HistoryTab._confirmDeleteStatic(
                          context,
                          health: widget.health,
                          user: widget.user,
                          metric: metric,
                        ),
              ),
          ],
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: HFColors.tintOf(context, HFColors.mint, HFColors.primary),
              borderRadius: HFRadius.medium,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.insights_rounded,
                  color: HFColors.primary,
                  size: 20,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Chạm hoặc kéo trên biểu đồ để xem từng điểm đo, nguồn dữ liệu '
                    'và mức tham khảo. Vùng xanh nhạt là khoảng bình thường.',
                    style: HFTypography.caption(context)
                        .copyWith(height: 1.45),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildChartCard(
    List<HealthMetric> series,
    bool isPressure,
    String Function(double) fmt,
    int digits,
  ) {
    final last = series.last;
    final status = HealthAssessor.assess(last);
    final statusColor = _levelColor(status.level);

    final primaryValues = [for (final m in series) m.value];
    final secondaryValues = [
      if (isPressure)
        for (final m in series) m.valueSecondary!,
    ];

    final summary = SeriesSummary.of(primaryValues)!;
    final secondarySummary = isPressure
        ? SeriesSummary.of(secondaryValues)
        : null;

    String stat(double Function(SeriesSummary) pick) {
      final main = fmt(pick(summary));
      final second = secondarySummary;
      return second == null ? main : '$main/${fmt(pick(second))}';
    }

    final bigValue = isPressure
        ? '${fmt(last.value)}/${fmt(last.valueSecondary!)}'
        : fmt(last.value);

    final previous = series.length >= 2 ? series[series.length - 2] : null;
    final diff = previous == null ? null : last.value - previous.value;

    return Container(
      padding: const EdgeInsets.all(18),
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
                  _type.label,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.textPrimary,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: AppTheme.background,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  '${series.length} lần ghi',
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppTheme.textSecondary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                bigValue,
                style: const TextStyle(
                  fontSize: 32,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.textPrimary,
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(left: 5, bottom: 5),
                child: Text(
                  _type.unit,
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppTheme.textSecondary,
                  ),
                ),
              ),
              const Spacer(),
              if (diff != null && !isPressure)
                Row(
                  children: [
                    Icon(
                      diff < 0
                          ? Icons.arrow_downward_rounded
                          : Icons.arrow_upward_rounded,
                      size: 15,
                      color: AppTheme.textSecondary,
                    ),
                    const SizedBox(width: 3),
                    Text(
                      diff.abs().toStringAsFixed(digits == 0 ? 0 : 1),
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  ],
                ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Text(
                'Lần ghi gần nhất: ${_formatShortDateTime(last.recordedAt)}',
                style: const TextStyle(
                  fontSize: 11,
                  color: AppTheme.textSecondary,
                ),
              ),
              const Spacer(),
              if (status.level != HealthLevel.unknown)
                Text(
                  status.label,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.bold,
                    color: statusColor,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 14),
          InteractiveMetricChart(
            series: series,
            type: _type,
            primaryColor: _metricColor(_type),
            fractionDigits: digits,
            userHeightCm: widget.user?.heightCm,
            height: 186,
          ),
          if (isPressure) ...[
            const SizedBox(height: 10),
            const Row(
              children: [
                _LegendDot(color: HFColors.heart, label: 'Tâm thu'),
                SizedBox(width: 16),
                _LegendDot(color: HFColors.hydration, label: 'Tâm trương'),
                SizedBox(width: 16),
                _LegendDot(color: HFColors.warning, label: 'Vạch ngưỡng'),
              ],
            ),
          ],
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _StatTile(label: 'Thấp nhất', value: stat((s) => s.min)),
              ),
              Expanded(
                child: _StatTile(
                  label: 'Trung bình',
                  value: stat((s) => s.average),
                ),
              ),
              Expanded(
                child: _StatTile(label: 'Cao nhất', value: stat((s) => s.max)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  static String _formatShortDateTime(DateTime d) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(d.day)}/${two(d.month)} ${two(d.hour)}:${two(d.minute)}';
  }
}

class _LegendDot extends StatelessWidget {
  final Color color;
  final String label;

  const _LegendDot({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 9,
          height: 9,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: const TextStyle(fontSize: 11, color: AppTheme.textSecondary),
        ),
      ],
    );
  }
}

class _StatTile extends StatelessWidget {
  final String label;
  final String value;

  const _StatTile({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 14.5,
            fontWeight: FontWeight.bold,
            color: AppTheme.textPrimary,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          label,
          style: const TextStyle(fontSize: 11, color: AppTheme.textSecondary),
        ),
      ],
    );
  }
}

/// Tab 4: Danh sách tất cả các lần ghi nhận
class _HistoryTab extends StatelessWidget {
  final HealthRepository health;
  final User? user;

  const _HistoryTab({required this.health, required this.user});

  @override
  Widget build(BuildContext context) {
    final metrics = [
      for (final metric in health.metrics)
        if (!metric.type.isDerived) metric,
    ];

    if (metrics.isEmpty) {
      return const _EmptyState(
        message: 'Chưa có lần ghi nhận nào. Hãy thêm chỉ số đầu tiên của bạn.',
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 26),
      children: [
        for (final metric in metrics)
          _HistoryRow(
            icon: _iconFor(metric.type),
            title: metric.type.label,
            date: _formatDateTime(metric.recordedAt),
            note: metric.note,
            value: metric.displayValue,
            color: _metricColor(metric.type),
            onEdit: user == null
                ? null
                : () => _showEditDialog(context, metric),
            onDelete: user == null
                ? null
                : () => _confirmDelete(context, metric),
          ),
        const SizedBox(height: 8),
        _AddMetricButton(health: health, user: user),
      ],
    );
  }

  void _confirmDelete(BuildContext context, HealthMetric metric) =>
      _confirmDeleteStatic(context, health: health, user: user, metric: metric);

  static void _confirmDeleteStatic(
    BuildContext context, {
    required HealthRepository health,
    required User? user,
    required HealthMetric metric,
  }) {
    if (user == null) return;
    final auth = AuthScope.of(context, listen: false);
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Xóa bản ghi?'),
        content: Text(
          'Bạn có chắc muốn xóa "${metric.type.label}: ${metric.displayValue}" không?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Hủy'),
          ),
          TextButton(
            onPressed: () async {
              AudioService().playTap();

              Navigator.of(dialogContext).pop();
              await health.deleteMetric(metric.id, user.id);
              if (metric.type == HealthMetricType.weight) {
                await _syncProfileWeight(auth, health);
              }
            },
            child: const Text('Xóa', style: TextStyle(color: AppTheme.danger)),
          ),
        ],
      ),
    );
  }

  void _showEditDialog(BuildContext context, HealthMetric metric) =>
      _showEditDialogStatic(context, health: health, metric: metric);

  static void _showEditDialogStatic(
    BuildContext context, {
    required HealthRepository health,
    required HealthMetric metric,
  }) {
    final auth = AuthScope.of(context, listen: false);
    final needsSecondary = metric.type == HealthMetricType.bloodPressure;

    final valueController = TextEditingController(text: _plain(metric.value));
    final secondaryController = TextEditingController(
      text: metric.valueSecondary == null ? '' : _plain(metric.valueSecondary!),
    );
    final noteController = TextEditingController(text: metric.note);
    var recordedAt = metric.recordedAt;
    var selectedSource = metric.source;
    String? errorMessage;

    showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: Text('Sửa ${metric.type.label.toLowerCase()}'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (errorMessage != null) ...[
                      ErrorBanner(message: errorMessage!),
                      const SizedBox(height: 12),
                    ],
                    TextField(
                      controller: valueController,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: InputDecoration(
                        labelText: 'Giá trị',
                        suffixText: needsSecondary
                            ? 'tâm thu'
                            : metric.type.unit,
                      ),
                    ),
                    if (needsSecondary) ...[
                      const SizedBox(height: 10),
                      TextField(
                        controller: secondaryController,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: const InputDecoration(
                          labelText: 'Huyết áp dưới',
                          suffixText: 'tâm trương',
                        ),
                      ),
                    ],
                    const SizedBox(height: 10),
                    HealthDateTimeField(
                      value: recordedAt,
                      onChanged: (date) =>
                          setDialogState(() => recordedAt = date),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final ctx in const [
                          'Lúc đói sáng ≥8h',
                          'Sau ăn 2 giờ',
                          'Trước ngủ',
                          'Sáng nghỉ 5p',
                          'Tối nghỉ ngơi',
                        ])
                          ActionChip(
                            label: Text(
                              ctx,
                              style: const TextStyle(fontSize: 11),
                            ),
                            visualDensity: VisualDensity.compact,
                            backgroundColor:
                                AppTheme.elevatedSurfaceOf(context),
                            side: BorderSide.none,
                            onPressed: () {
                              final cur = noteController.text.trim();
                              noteController.text =
                                  cur.isEmpty ? ctx : '$cur · $ctx';
                              setDialogState(() {});
                            },
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          for (final src in const [
                            ('manual', 'Nhập tay'),
                            ('home_device', 'Máy đo tại nhà'),
                            ('clinic', 'Phòng khám'),
                          ])
                            ChoiceChip(
                              label: Text(
                                src.$2,
                                style: const TextStyle(fontSize: 11),
                              ),
                              selected: selectedSource == src.$1,
                              showCheckmark: false,
                              visualDensity: VisualDensity.compact,
                              selectedColor: HFColors.primary,
                              labelStyle: TextStyle(
                                color: selectedSource == src.$1
                                    ? Colors.white
                                    : HFColors.textPrimaryOf(context),
                                fontWeight: FontWeight.w600,
                              ),
                              onSelected: (_) =>
                                  setDialogState(() => selectedSource = src.$1),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: noteController,
                      decoration: const InputDecoration(labelText: 'Ghi chú'),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: const Text('Hủy'),
                ),
                ElevatedButton(
                  onPressed: () async {
                    AudioService().playTap();

                    final value = HealthValidator.parseNumber(
                      valueController.text,
                    );
                    final secondary = needsSecondary
                        ? HealthValidator.parseNumber(secondaryController.text)
                        : null;

                    // Kiểm tra giống form thêm: khoảng hợp lý, không ở tương
                    // lai, ghi chú không quá dài.
                    final error =
                        HealthValidator.validate(
                          metric.type,
                          value,
                          secondary: secondary,
                        ) ??
                        HealthValidator.validateRecordedAt(recordedAt) ??
                        HealthValidator.validateNote(noteController.text);
                    if (error != null) {
                      setDialogState(() => errorMessage = error);
                      return;
                    }

                    await health.updateMetric(
                      metric.copyWith(
                        value: value!,
                        valueSecondary: secondary,
                        recordedAt: recordedAt,
                        note: noteController.text.trim(),
                        source: selectedSource,
                      ),
                      heightCm: auth.currentUser?.heightCm,
                    );
                    if (dialogContext.mounted) {
                      Navigator.of(dialogContext).pop();
                    }
                    if (metric.type == HealthMetricType.weight) {
                      await _syncProfileWeight(auth, health);
                    }
                  },
                  child: const Text('Lưu'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  static String _plain(double number) {
    return number == number.roundToDouble()
        ? number.toInt().toString()
        : number.toString();
  }

  static IconData _iconFor(HealthMetricType type) {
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

  static String _formatDateTime(DateTime date) {
    final now = DateTime.now();
    final isToday =
        date.year == now.year && date.month == now.month && date.day == now.day;
    final time =
        '${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
    if (isToday) return 'Hôm nay, $time';
    return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}, $time';
  }
}

class _MetricCard extends StatelessWidget {
  final _MetricData data;

  /// Thẻ rộng hai cột, dành cho chỉ số cần chú ý nhất.
  final bool wide;

  final VoidCallback? onTap;

  const _MetricCard({required this.data, this.wide = false, this.onTap});

  @override
  Widget build(BuildContext context) {
    // Chỉ số lệch ngưỡng có viền theo mức độ; thẻ rộng thêm quầng sáng.
    final accent = data.severity > 0 ? heroLevelColor(data.level) : null;

    return Container(
      decoration: BoxDecoration(
        color: AppTheme.surfaceOf(context),
        borderRadius: BorderRadius.circular(18),
        border: accent == null ? null : Border.all(color: accent, width: 1.6),
        boxShadow: wide && accent != null
            ? [
                BoxShadow(
                  color: accent.withValues(alpha: 0.38),
                  blurRadius: 22,
                  spreadRadius: 1,
                ),
              ]
            : null,
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Padding(
            padding: EdgeInsets.all(wide ? 16 : 14),
            child: wide ? _buildWide() : _buildCompact(),
          ),
        ),
      ),
    );
  }

  Widget _iconBox(double size) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: data.background,
        borderRadius: BorderRadius.circular(size / 3),
      ),
      child: Icon(data.icon, color: data.color, size: size * 0.57),
    );
  }

  Widget _viz() {
    switch (data.viz) {
      case _MetricViz.bars:
        return SleepBars(values: data.series, color: data.color);
      case _MetricViz.ecg:
        return EcgLine(
          bpm: data.series.isEmpty ? null : data.series.last,
          color: data.color,
        );
      case _MetricViz.line:
        return Sparkline(values: data.series, color: data.color);
    }
  }

  Widget _buildWide() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _buildWideTop(),
        const SizedBox(height: 12),
        SizedBox(height: 44, child: _viz()),
      ],
    );
  }

  Widget _buildWideTop() {
    return Row(
      children: [
        _iconBox(46),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                data.title,
                style: const TextStyle(
                  fontSize: 13,
                  color: AppTheme.textSecondary,
                ),
              ),
              const SizedBox(height: 2),
              AnimatedNumberText(
                data.value,
                style: const TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.textPrimary,
                ),
              ),
            ],
          ),
        ),
        // Giới hạn bề rộng để nhãn dài tự xuống dòng thay vì tràn khỏi thẻ.
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 132),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: data.noteColor.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              data.note,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: data.noteColor,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildCompact() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Row(
          children: [
            _iconBox(30),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                data.title,
                style: const TextStyle(
                  fontSize: 12,
                  color: AppTheme.textSecondary,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        AnimatedNumberText(
          data.value,
          style: const TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.bold,
            color: AppTheme.textPrimary,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          data.note,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w600,
            color: data.noteColor,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          data.updatedText,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 9.5,
            color: AppTheme.textSecondary,
          ),
        ),
        const SizedBox(height: 6),
        // Hình vẽ lấy phần chiều cao còn lại nên không bao giờ gây tràn thẻ.
        Expanded(child: _viz()),
      ],
    );
  }
}

class _HistoryRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String date;
  final String note;
  final String? sourceLabel;
  final String value;
  final Color color;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  const _HistoryRow({
    required this.icon,
    required this.title,
    required this.date,
    this.note = '',
    this.sourceLabel,
    required this.value,
    required this.color,
    this.onEdit,
    this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppTheme.surfaceOf(context),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          CircleAvatar(
            backgroundColor: color.withValues(alpha: 0.15),
            child: Icon(icon, color: color, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                    color: AppTheme.textPrimaryOf(context),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  sourceLabel != null && sourceLabel!.isNotEmpty
                      ? '$date · $sourceLabel'
                      : date,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppTheme.textSecondary,
                    fontSize: 11.5,
                  ),
                ),
                if (note.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    note,
                    style: const TextStyle(
                      color: AppTheme.textSecondary,
                      fontSize: 11.5,
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                ],
              ],
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 15,
              color: color,
            ),
          ),
          if (onEdit != null)
            IconButton(
              icon: const Icon(Icons.edit_outlined, size: 20),
              onPressed: onEdit,
            ),
          if (onDelete != null)
            IconButton(
              icon: const Icon(
                Icons.delete_outline_rounded,
                color: AppTheme.danger,
                size: 20,
              ),
              onPressed: onDelete,
            ),
        ],
      ),
    );
  }
}

class _AddMetricButton extends StatelessWidget {
  final HealthRepository health;
  final User? user;

  const _AddMetricButton({required this.health, required this.user});

  static void openDialog(
    BuildContext screenContext, {
    required HealthRepository health,
    required User? user,
    HealthMetricType? initialType,
  }) {
    _AddMetricButton(health: health, user: user)._showAddMetricDialog(
      screenContext,
      initialType: initialType,
    );
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 52,
      child: ElevatedButton.icon(
        onPressed: () => _showAddMetricDialog(context),
        icon: const Icon(Icons.add_rounded),
        label: const Text(
          'Thêm chỉ số',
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
    );
  }

  void _showAddMetricDialog(
    BuildContext screenContext, {
    HealthMetricType? initialType,
  }) {
    final auth = AuthScope.of(screenContext, listen: false);
    final currentUser = user;
    if (currentUser == null) return;

    var selectedType = initialType ?? HealthMetricType.weight;
    var recordedAt = DateTime.now();
    var selectedSource = 'manual';
    final valueController = TextEditingController();
    final secondaryController = TextEditingController();
    final noteController = TextEditingController();
    String? errorMessage;

    final voice = VoiceInput();
    var listening = false;
    var closed = false;
    String? voiceHint;

    showDialog<void>(
      context: screenContext,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (dialogInnerContext, setDialogState) {
            final needsSecondary =
                selectedType == HealthMetricType.bloodPressure;

            String fmt(double v) =>
                v == v.roundToDouble() ? v.toInt().toString() : v.toString();

            void applyVoice(String text, bool isFinal) {
              if (closed || !dialogInnerContext.mounted) return;
              if (!isFinal) {
                setDialogState(() => voiceHint = '"$text"');
                return;
              }
              final r = VoiceMetricParser.parse(text);
              setDialogState(() {
                listening = false;
                if (!r.isOk) {
                  voiceHint = r.error;
                  return;
                }
                final type = r.type!;
                if (!HealthMetricType.userEntered.contains(type)) {
                  voiceHint = 'Loại chỉ số này không nhập tay được.';
                  return;
                }
                selectedType = type;
                selectedSource = 'voice';
                valueController.text = fmt(r.value!);
                secondaryController.text = r.secondary != null
                    ? fmt(r.secondary!)
                    : '';
                errorMessage = null;
                voiceHint = r.convertedFromMmol
                    ? 'Đã đổi mmol/L sang mg/dL. Hãy kiểm tra lại rồi bấm Lưu.'
                    : 'Đã điền: "$text". Hãy kiểm tra lại rồi bấm Lưu.';
              });
            }

            Future<void> toggleVoice() async {
              if (listening) {
                await voice.stop();
                if (!closed && dialogInnerContext.mounted) {
                  setDialogState(() => listening = false);
                }
                return;
              }
              final ok = await voice.init(
                onError: (message) {
                  if (closed || !dialogInnerContext.mounted) return;
                  setDialogState(() {
                    listening = false;
                    voiceHint = 'Lỗi micro: $message';
                  });
                },
              );
              if (closed || !dialogInnerContext.mounted) return;
              if (!ok) {
                setDialogState(
                  () => voiceHint = 'Không dùng được micro. Hãy cấp quyền micro cho ứng dụng.',
                );
                return;
              }
              setDialogState(() {
                listening = true;
                voiceHint = voice.hasVietnamese
                    ? 'Đang nghe... ví dụ: "huyết áp 120 trên 80"'
                    : 'Máy chưa có gói tiếng Việt, kết quả có thể kém chính xác.';
              });
              await voice.listen(onResult: applyVoice);
            }

            return AlertDialog(
              title: const Text('Thêm chỉ số'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (errorMessage != null) ...[
                      ErrorBanner(message: errorMessage!),
                      const SizedBox(height: 12),
                    ],
                    Align(
                      alignment: Alignment.centerLeft,
                      child: OutlinedButton.icon(
                        onPressed: toggleVoice,
                        icon: Icon(
                          listening ? Icons.stop_rounded : Icons.mic_rounded,
                        ),
                        label: Text(listening ? 'Dừng' : 'Nói để nhập'),
                      ),
                    ),
                    if (voiceHint != null) ...[
                      const SizedBox(height: 6),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          voiceHint!,
                          style: Theme.of(dialogInnerContext)
                              .textTheme
                              .bodySmall,
                        ),
                      ),
                    ],
                    const SizedBox(height: 10),
                    DropdownButtonFormField<HealthMetricType>(
                      initialValue: selectedType,
                      decoration: const InputDecoration(
                        labelText: 'Loại chỉ số',
                      ),
                      items: HealthMetricType.userEntered.map((type) {
                        return DropdownMenuItem(
                          value: type,
                          child: Text(type.label),
                        );
                      }).toList(),
                      onChanged: (type) {
                        if (type != null) {
                          setDialogState(() {
                            selectedType = type;
                            errorMessage = null;
                          });
                        }
                      },
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: valueController,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      onChanged: (_) => setDialogState(() {}),
                      decoration: InputDecoration(
                        labelText: 'Giá trị',
                        suffixText: needsSecondary
                            ? 'tâm thu'
                            : selectedType.unit,
                      ),
                    ),
                    if (selectedType == HealthMetricType.weight &&
                        (auth.currentUser?.heightCm ?? 0) > 0) ...[
                      () {
                        final w = HealthValidator.parseNumber(
                          valueController.text,
                        );
                        if (w == null || w < 20 || w > 300) {
                          return const SizedBox.shrink();
                        }
                        final bmi = HealthAssessor.calculateBmi(
                          w,
                          auth.currentUser!.heightCm,
                        );
                        if (bmi == null) {
                          return const SizedBox.shrink();
                        }
                        final st = HealthAssessor.bmi(bmi);
                        return Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: _levelColor(st.level)
                                    .withValues(alpha: 0.12),
                                borderRadius: HFRadius.full,
                              ),
                              child: Text(
                                'BMI tự tính: ${bmi.toStringAsFixed(1)} · ${st.label}',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: _levelColor(st.level),
                                ),
                              ),
                            ),
                          ),
                        );
                      }(),
                    ],
                    if (needsSecondary) ...[
                      const SizedBox(height: 10),
                      TextField(
                        controller: secondaryController,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: const InputDecoration(
                          labelText: 'Huyết áp dưới',
                          suffixText: 'tâm trương',
                        ),
                      ),
                    ],
                    const SizedBox(height: 10),
                    HealthDateTimeField(
                      value: recordedAt,
                      onChanged: (date) =>
                          setDialogState(() => recordedAt = date),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final ctx in const [
                          'Lúc đói sáng ≥8h',
                          'Sau ăn 2 giờ',
                          'Trước ngủ',
                          'Sáng nghỉ 5p',
                          'Tối nghỉ ngơi',
                        ])
                          ActionChip(
                            label: Text(
                              ctx,
                              style: const TextStyle(fontSize: 11),
                            ),
                            visualDensity: VisualDensity.compact,
                            backgroundColor: AppTheme.elevatedSurfaceOf(
                              dialogInnerContext,
                            ),
                            side: BorderSide.none,
                            onPressed: () {
                              final cur = noteController.text.trim();
                              noteController.text =
                                  cur.isEmpty ? ctx : '$cur · $ctx';
                              setDialogState(() {});
                            },
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          for (final src in const [
                            ('manual', 'Nhập tay'),
                            ('home_device', 'Máy đo tại nhà'),
                            ('clinic', 'Phòng khám'),
                          ])
                            ChoiceChip(
                              label: Text(
                                src.$2,
                                style: const TextStyle(fontSize: 11),
                              ),
                              selected: selectedSource == src.$1,
                              showCheckmark: false,
                              visualDensity: VisualDensity.compact,
                              selectedColor: HFColors.primary,
                              labelStyle: TextStyle(
                                color: selectedSource == src.$1
                                    ? Colors.white
                                    : HFColors.textPrimaryOf(dialogInnerContext),
                                fontWeight: FontWeight.w600,
                              ),
                              onSelected: (_) =>
                                  setDialogState(() => selectedSource = src.$1),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: noteController,
                      decoration: const InputDecoration(labelText: 'Ghi chú'),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: const Text('Hủy'),
                ),
                ElevatedButton(
                  onPressed: () async {
                    final value = HealthValidator.parseNumber(
                      valueController.text,
                    );
                    final secondary = needsSecondary
                        ? HealthValidator.parseNumber(secondaryController.text)
                        : null;

                    final error =
                        HealthValidator.validate(
                          selectedType,
                          value,
                          secondary: secondary,
                        ) ??
                        HealthValidator.validateRecordedAt(recordedAt) ??
                        HealthValidator.validateNote(noteController.text);
                    if (error != null) {
                      setDialogState(() => errorMessage = error);
                      return;
                    }

                    AudioService().playTap();

                    final metric = HealthMetric(
                      id: 'metric-${selectedType.storeName}-${DateTime.now().microsecondsSinceEpoch}',
                      userId: currentUser.id,
                      type: selectedType,
                      value: value!,
                      valueSecondary: secondary,
                      recordedAt: recordedAt,
                      note: noteController.text.trim(),
                      source: selectedSource,
                    );

                    await health.addMetric(
                      metric,
                      heightCm: auth.currentUser?.heightCm,
                    );
                    if (dialogContext.mounted) {
                      Navigator.of(dialogContext).pop();
                    }
                    if (selectedType == HealthMetricType.weight) {
                      await _syncProfileWeight(auth, health);
                    }
                  },
                  child: const Text('Lưu'),
                ),
              ],
            );
          },
        );
      },
    ).whenComplete(() {
      closed = true;
      voice.dispose();
    });
  }
}

class _EmptyState extends StatelessWidget {
  final String message;

  const _EmptyState({required this.message});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const HealthEmptyArt(size: 128),
            const SizedBox(height: 16),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 13,
                height: 1.5,
                color: Colors.white70,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
