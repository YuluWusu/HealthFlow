import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show HapticFeedback;

import '../../data/app_scope.dart';
import '../../data/auth_scope.dart';
import '../../data/nutrition_repository.dart';
import '../../models/nutrition.dart';
import '../../models/nutrition_goals.dart';
import '../../screens/add_food_screen.dart';
import '../../services/cross_module_intelligence.dart';
import '../../utils/nutrition_insights.dart';
import 'nutrition_design_system.dart';
import 'nutrition_food_sheet.dart';

/// Tab Thống kê Dinh dưỡng (Emerald Glassmorphism v2.4) dùng 100% dữ liệu thật.
class NutritionStatsTab extends StatefulWidget {
  const NutritionStatsTab({
    super.key,
    required this.nutrition,
  });

  final NutritionRepository nutrition;

  @override
  State<NutritionStatsTab> createState() => _NutritionStatsTabState();
}

class _NutritionStatsTabState extends State<NutritionStatsTab>
    with AutomaticKeepAliveClientMixin {
  /// 0 = Ngày, 1 = Tuần (7 ngày), 2 = Tháng (30 ngày).
  int _range = 0;

  /// Ngày cuối của khoảng Tuần/Tháng đang xem. Tách riêng khỏi ngày đang chọn
  /// để bấm vào một cột không làm khung biểu đồ bị dịch đi.
  late DateTime _windowEnd = widget.nutrition.selectedDay;

  NutritionReport _report = NutritionReport.empty;
  List<DayWater> _waterData = const [];
  bool _reportLoaded = false;
  String _lastFetchKey = '';

  NutritionRepository get nutrition => widget.nutrition;

  int get _days => _range == 0 ? 1 : (_range == 1 ? 7 : 30);

  DateTime get _effectiveEnd => _range == 0 ? nutrition.selectedDay : _windowEnd;

  static DateTime get _today {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  bool get _canGoNext => _windowEnd.isBefore(_today);

  @override
  bool get wantKeepAlive => true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _refreshData();
  }

  @override
  void didUpdateWidget(covariant NutritionStatsTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    _refreshData();
  }

  void _refreshData() {
    final n = widget.nutrition;
    final user = AuthScope.of(context, listen: false).currentUser;
    if (user == null) return;

    final end = _effectiveEnd;
    final key = '${user.id}-$_days-${end.millisecondsSinceEpoch}-'
        '${n.summary.calories}-${n.summary.sugar.round()}-'
        '${n.summary.sodium.round()}-${n.summary.fiber.round()}-'
        '${n.todayEntries.length}-${n.ingredients.length}-${n.waterMl}';
    if (key == _lastFetchKey) return;
    _lastFetchKey = key;

    final requestKey = key;
    final days = _days;

    n.nutritionReport(user.id, end, days: days).then((report) {
      if (!mounted || _lastFetchKey != requestKey) return;
      setState(() {
        _report = report;
        _reportLoaded = true;
      });
    });

    if (_range != 0) {
      n.waterLastDays(user.id, end, days: days).then((data) {
        if (!mounted || _lastFetchKey != requestKey) return;
        setState(() => _waterData = data);
      });
    }
  }

  void _shiftWindow(int direction) {
    var next = DateTime(
      _windowEnd.year,
      _windowEnd.month,
      _windowEnd.day + direction * _days,
    );
    if (direction > 0 && next.isAfter(_today)) next = _today;
    setState(() {
      _windowEnd = next;
      _reportLoaded = false;
    });
    _refreshData();
  }

  Future<void> _pickWindowEnd() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _windowEnd.isAfter(_today) ? _today : _windowEnd,
      firstDate: DateTime(_today.year - 2, 1, 1),
      lastDate: _today,
      helpText: 'Chọn ngày cuối của khoảng xem',
      cancelText: 'Hủy',
      confirmText: 'Xem',
    );
    if (picked != null && mounted) {
      setState(() {
        _windowEnd = DateTime(picked.year, picked.month, picked.day);
        _reportLoaded = false;
      });
      _refreshData();
    }
  }

  Future<void> _pickDay() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: nutrition.selectedDay,
      firstDate: DateTime(_today.year - 2, 1, 1),
      lastDate: DateTime(_today.year + 1, 12, 31),
      helpText: 'Chọn ngày xem',
      cancelText: 'Hủy',
      confirmText: 'Xem',
    );
    if (picked != null) {
      await nutrition.selectDay(picked);
      if (mounted) _refreshData();
    }
  }

  void _onRangeChanged(int nextRange) {
    if (_range == nextRange) return;
    setState(() {
      _range = nextRange;
      _windowEnd = nutrition.selectedDay;
      _reportLoaded = false;
    });
    _refreshData();
  }

  void _addSuggestion(SuggestedFood item) {
    nutrition.addToCart(item.food, portion: item.portion);
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('Đã thêm ${item.label} vào giỏ'),
          duration: const Duration(seconds: 4),
          action: SnackBarAction(
            label: 'Chọn bữa',
            onPressed: () => navigator.push(
              MaterialPageRoute<void>(
                builder: (_) => AddFoodScreen(
                  initialSlot: mealSlotForNow(),
                  initialByGrams: true,
                ),
              ),
            ),
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    // Đảm bảo luôn làm mới khi NutritionRepository thông báo thay đổi.
    _refreshData();

    final user = AuthScope.of(context, listen: false).currentUser;
    final healthGoal = user?.healthGoal ?? 'Giữ dáng';
    final summary = nutrition.summary;
    final targets = nutrition.macroTargets(healthGoal);
    final dietMode = nutrition.effectiveDietMode(healthGoal);
    final limits = NutritionLimits(
      calorieGoal: summary.calorieGoal,
      weightKg: user?.weightKg,
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 700;
        final hPad = constraints.maxWidth < 400 ? 14.0 : 20.0;

        return NutritionScrollTopWrapper(
          builder: (scroll) => ListView(
            controller: scroll,
            padding: EdgeInsets.fromLTRB(hPad, 8, hPad, 28),
            children: [
              _TopFilterHeader(
                range: _range,
                selectedDay: nutrition.selectedDay,
                isToday: nutrition.isToday,
                windowEnd: _windowEnd,
                days: _days,
                canGoNext: _canGoNext,
                onRangeChanged: _onRangeChanged,
                onPickDay: _pickDay,
                onJumpToday: () async {
                  await nutrition.selectDay(_today);
                  if (mounted) _refreshData();
                },
                onPrevWindow: () => _shiftWindow(-1),
                onNextWindow: () => _shiftWindow(1),
                onTodayWindow: () {
                  setState(() {
                    _windowEnd = _today;
                    _reportLoaded = false;
                  });
                  _refreshData();
                },
                onPickWindowEnd: _pickWindowEnd,
              ),
              const SizedBox(height: 14),
              if (_range == 0)
                ..._buildDaySections(
                  summary: summary,
                  targets: targets,
                  dietMode: dietMode,
                  limits: limits,
                  wide: wide,
                )
              else
                ..._buildPeriodSections(
                  summary: summary,
                  targets: targets,
                  dietMode: dietMode,
                  limits: limits,
                  wide: wide,
                ),
            ],
          ),
        );
      },
    );
  }

  List<Widget> _buildDaySections({
    required NutritionSummary summary,
    required MacroTargets targets,
    required DietMode dietMode,
    required NutritionLimits limits,
    required bool wide,
  }) {
    if (summary.calories == 0) {
      return [
        _StatsEmptyCard(
          onAddFood: () => chooseNutritionAddFood(context, nutrition),
        ),
        const SizedBox(height: 16),
        _WaterDayStatsCard(nutrition: nutrition),
      ];
    }

    final calorieCard = _CalorieDonutCard(
      title: 'Tổng calo hôm nay',
      subtitle: nutrition.isToday
          ? 'So với mục tiêu hàng ngày'
          : 'Ngày ${formatShortDay(nutrition.selectedDay)}',
      calories: summary.calories,
      goal: summary.calorieGoal,
      averageMode: false,
    );

    final macroCard = _MacroBreakdownCard(
      title: 'Protein, Carb & Fat',
      dietLabel: dietMode.label,
      proteinG: summary.protein,
      carbsG: summary.carbs,
      fatG: summary.fat,
      proteinPct: summary.proteinPercent,
      carbsPct: summary.carbsPercent,
      fatPct: summary.fatPercent,
      targets: targets,
      isAverage: false,
    );

    return [
      if (wide)
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: calorieCard),
            const SizedBox(width: 14),
            Expanded(child: macroCard),
          ],
        )
      else ...[
        calorieCard,
        const SizedBox(height: 14),
        macroCard,
      ],
      const SizedBox(height: 14),
      _MealSlotDistributionCard(
        nutrition: nutrition,
        totalCalories: summary.calories,
        calorieGoal: summary.calorieGoal,
      ),
      const SizedBox(height: 14),
      _MicroDayCard(
        summary: summary,
        limits: limits,
      ),
      const SizedBox(height: 14),
      _AnalysisCard(
        report: _report,
        loaded: _reportLoaded,
        nutrition: nutrition,
        limits: limits,
        days: 1,
        onPickFood: _addSuggestion,
      ),
      const SizedBox(height: 14),
      _WaterDayStatsCard(nutrition: nutrition),
    ];
  }

  List<Widget> _buildPeriodSections({
    required NutritionSummary summary,
    required MacroTargets targets,
    required DietMode dietMode,
    required NutritionLimits limits,
    required bool wide,
  }) {
    final daysData = _report.days;
    final logged = daysData.where((d) => d.hasData && d.calories > 0).toList();
    final avgCalories = logged.isEmpty
        ? 0
        : (logged.fold<int>(0, (a, d) => a + d.calories) / logged.length)
            .round();
    final totalCalories = logged.fold<int>(0, (a, d) => a + d.calories);
    final goal = summary.calorieGoal;
    final onTargetDays = logged
        .where((d) => goal > 0 && d.calories >= goal * 0.7 && d.calories <= goal)
        .length;

    final avgProtein = logged.isEmpty
        ? 0.0
        : logged.fold<double>(0, (a, d) => a + d.protein) / logged.length;
    final avgCarbs = logged.isEmpty
        ? 0.0
        : logged.fold<double>(0, (a, d) => a + d.carbs) / logged.length;
    final avgFat = logged.isEmpty
        ? 0.0
        : logged.fold<double>(0, (a, d) => a + d.fat) / logged.length;
    final macroKcal = avgProtein * 4 + avgCarbs * 4 + avgFat * 9;
    final pPct = macroKcal > 0 ? (avgProtein * 4) / macroKcal : 0.0;
    final cPct = macroKcal > 0 ? (avgCarbs * 4) / macroKcal : 0.0;
    final fPct = macroKcal > 0 ? (avgFat * 9) / macroKcal : 0.0;

    final avgSodium = logged.isEmpty
        ? 0.0
        : logged.fold<double>(0, (a, d) => a + d.sodium) / logged.length;
    final highSodiumDays =
        logged.where((d) => d.sodium > limits.sodiumMaxMg).length;

    final calorieCard = _CalorieDonutCard(
      title: _range == 1 ? 'Trung bình 7 ngày' : 'Trung bình 30 ngày',
      subtitle: logged.isEmpty
          ? 'Chưa có dữ liệu ghi nhận'
          : '${logged.length}/$_days ngày có nhật ký',
      calories: avgCalories,
      goal: goal,
      averageMode: true,
      footerStats: [
        _StatPill(
          label: 'Trung bình/ngày',
          value: '$avgCalories kcal',
          color: NutritionPalette.textPrimaryOf(context),
        ),
        _StatPill(
          label: 'Đạt mục tiêu',
          value: '$onTargetDays ngày',
          color: NutritionPalette.emerald,
        ),
        _StatPill(
          label: 'Tổng cộng',
          value: '$totalCalories kcal',
          color: NutritionPalette.textPrimaryOf(context),
        ),
      ],
    );

    final macroCard = _MacroBreakdownCard(
      title: 'Macro trung bình/ngày',
      dietLabel: dietMode.label,
      proteinG: avgProtein,
      carbsG: avgCarbs,
      fatG: avgFat,
      proteinPct: pPct,
      carbsPct: cPct,
      fatPct: fPct,
      targets: targets,
      isAverage: true,
    );

    return [
      if (!_reportLoaded) ...[
        const NutritionWhiteCard(
          child: NutritionSkeletonList(count: 3, itemHeight: 78),
        ),
      ] else ...[
        if (wide)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: calorieCard),
              const SizedBox(width: 14),
              Expanded(child: macroCard),
            ],
          )
        else ...[
          calorieCard,
          const SizedBox(height: 14),
          macroCard,
        ],
        const SizedBox(height: 14),
        _CaloriePeriodChartCard(
          data: daysData,
          goal: goal,
          days: _days,
          selectedDay: nutrition.selectedDay,
          onSelectDay: (d) => nutrition.selectDay(d),
        ),
        const SizedBox(height: 14),
        if (avgSodium > limits.sodiumMaxMg || highSodiumDays > 0) ...[
          _SodiumWarningBanner(
            sodiumMg: avgSodium > limits.sodiumMaxMg
                ? avgSodium
                : logged
                    .map((d) => d.sodium)
                    .reduce((a, b) => a > b ? a : b),
            limitMg: limits.sodiumMaxMg,
            isPeriod: true,
            highDays: highSodiumDays,
            loggedDays: logged.length,
            isAverageOver: avgSodium > limits.sodiumMaxMg,
          ),
          const SizedBox(height: 14),
        ],
        _NutrientChartCard(
          data: daysData,
          limits: limits,
          days: _days,
          selectedDay: nutrition.selectedDay,
          onSelectDay: (d) => nutrition.selectDay(d),
        ),
        const SizedBox(height: 14),
        _AnalysisCard(
          report: _report,
          loaded: _reportLoaded,
          nutrition: nutrition,
          limits: limits,
          days: _days,
          onPickFood: _addSuggestion,
        ),
        const SizedBox(height: 14),
        _WaterChartCard(
          data: _waterData,
          days: _days,
          selectedDay: nutrition.selectedDay,
          onSelectDay: (d) => nutrition.selectDay(d),
        ),
      ],
    ];
  }
}

// ---------------------------------------------------------------------------
// Semantic helpers & formatters
// ---------------------------------------------------------------------------

String _fmtMetric(double v) {
  if (v >= 100) return v.round().toString();
  final s = v.toStringAsFixed(1);
  return (s.endsWith('.0') ? s.substring(0, s.length - 2) : s)
      .replaceAll('.', ',');
}

/// Màu ngữ nghĩa theo mục tiêu calo:
/// - Xanh (`#10B981`): trong khoảng tốt (70–100%).
/// - Cam (`#F59E0B`): cần chú ý (101–115% hoặc <70%).
/// - Đỏ (`#EF4444`): vượt ngưỡng (>115%).
Color _calorieStatusColor(int kcal, int goal) {
  if (goal <= 0 || kcal <= 0) return NutritionPalette.textSecondary;
  final ratio = kcal / goal;
  if (ratio > 1.15) return NutritionPalette.overLimit;
  if (ratio > 1.0) return NutritionPalette.warn;
  if (ratio < 0.70) return NutritionPalette.warn;
  return NutritionPalette.emerald;
}

String _calorieStatusLabel(int kcal, int goal) {
  if (goal <= 0 || kcal <= 0) return 'Chưa có dữ liệu';
  final ratio = kcal / goal;
  if (ratio > 1.15) return 'Vượt ngưỡng';
  if (ratio > 1.0) return 'Hơi cao';
  if (ratio < 0.70) return 'Còn thấp';
  return 'Đạt mục tiêu';
}

const List<String> _weekdaysShort = ['T2', 'T3', 'T4', 'T5', 'T6', 'T7', 'CN'];

// ---------------------------------------------------------------------------
// Top filter & Window navigation
// ---------------------------------------------------------------------------

class _TopFilterHeader extends StatelessWidget {
  const _TopFilterHeader({
    required this.range,
    required this.selectedDay,
    required this.isToday,
    required this.windowEnd,
    required this.days,
    required this.canGoNext,
    required this.onRangeChanged,
    required this.onPickDay,
    required this.onJumpToday,
    required this.onPrevWindow,
    required this.onNextWindow,
    required this.onTodayWindow,
    required this.onPickWindowEnd,
  });

  final int range;
  final DateTime selectedDay;
  final bool isToday;
  final DateTime windowEnd;
  final int days;
  final bool canGoNext;
  final ValueChanged<int> onRangeChanged;
  final VoidCallback onPickDay;
  final VoidCallback onJumpToday;
  final VoidCallback onPrevWindow;
  final VoidCallback onNextWindow;
  final VoidCallback onTodayWindow;
  final VoidCallback onPickWindowEnd;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        NutritionSegmentedControl(
          labels: const ['Ngày', 'Tuần', 'Tháng'],
          icons: const [
            Icons.today_rounded,
            Icons.view_week_rounded,
            Icons.calendar_month_rounded,
          ],
          selectedIndex: range,
          onChanged: onRangeChanged,
        ),
        const SizedBox(height: 10),
        if (range == 0)
          _DaySelectorBar(
            selectedDay: selectedDay,
            isToday: isToday,
            onPickDay: onPickDay,
            onJumpToday: onJumpToday,
          )
        else
          _WindowNav(
            end: windowEnd,
            days: days,
            canNext: canGoNext,
            onPrev: onPrevWindow,
            onNext: onNextWindow,
            onToday: onTodayWindow,
            onPick: onPickWindowEnd,
          ),
      ],
    );
  }
}

class _DaySelectorBar extends StatelessWidget {
  const _DaySelectorBar({
    required this.selectedDay,
    required this.isToday,
    required this.onPickDay,
    required this.onJumpToday,
  });

  final DateTime selectedDay;
  final bool isToday;
  final VoidCallback onPickDay;
  final VoidCallback onJumpToday;

  @override
  Widget build(BuildContext context) {
    return NutritionWhiteCard(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      radius: 16,
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: NutritionPalette.mintSurfaceOf(context),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(
              Icons.calendar_today_rounded,
              size: 16,
              color: NutritionPalette.emeraldDeep,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: InkWell(
              onTap: onPickDay,
              borderRadius: BorderRadius.circular(10),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: Text(
                        isToday
                            ? 'Hôm nay · ${formatShortDay(selectedDay)}'
                            : formatNutritionDay(selectedDay),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: NutritionPalette.textPrimaryOf(context),
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    Icon(
                      Icons.expand_more_rounded,
                      size: 18,
                      color: NutritionPalette.textSecondaryOf(context),
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (!isToday)
            TextButton(
              onPressed: onJumpToday,
              style: TextButton.styleFrom(
                visualDensity: VisualDensity.compact,
                foregroundColor: NutritionPalette.emeraldDeep,
                backgroundColor: NutritionPalette.mintSurfaceOf(context),
                padding: const EdgeInsets.symmetric(horizontal: 10),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: const Text(
                'Hôm nay',
                style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
              ),
            )
          else
            IconButton(
              tooltip: 'Chọn ngày',
              visualDensity: VisualDensity.compact,
              onPressed: onPickDay,
              icon: Icon(
                Icons.date_range_rounded,
                size: 19,
                color: NutritionPalette.textSecondaryOf(context),
              ),
            ),
        ],
      ),
    );
  }
}

class _WindowNav extends StatelessWidget {
  const _WindowNav({
    required this.end,
    required this.days,
    required this.canNext,
    required this.onPrev,
    required this.onNext,
    required this.onToday,
    required this.onPick,
  });

  final DateTime end;
  final int days;
  final bool canNext;
  final VoidCallback onPrev;
  final VoidCallback onNext;
  final VoidCallback onToday;
  final VoidCallback onPick;

  @override
  Widget build(BuildContext context) {
    final start = DateTime(end.year, end.month, end.day - (days - 1));
    final unit = days == 7 ? 'tuần' : 'tháng';
    return NutritionWhiteCard(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
      radius: 16,
      child: Row(
        children: [
          IconButton(
            tooltip: '${unit[0].toUpperCase()}${unit.substring(1)} trước',
            visualDensity: VisualDensity.compact,
            onPressed: onPrev,
            icon: Icon(
              Icons.chevron_left_rounded,
              color: NutritionPalette.textPrimaryOf(context),
            ),
          ),
          Expanded(
            child: InkWell(
              onTap: onPick,
              borderRadius: BorderRadius.circular(10),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          '${formatShortDay(start)} – ${formatShortDay(end)}',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: NutritionPalette.textPrimaryOf(context),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 5),
                    const Icon(
                      Icons.calendar_month_rounded,
                      size: 16,
                      color: NutritionPalette.emeraldDeep,
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (canNext)
            Padding(
              padding: const EdgeInsets.only(right: 2),
              child: TextButton(
                onPressed: onToday,
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  foregroundColor: NutritionPalette.emeraldDeep,
                  backgroundColor: NutritionPalette.mintSurfaceOf(context),
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  minimumSize: const Size(0, 30),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                child: const Text(
                  'Hôm nay',
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
                ),
              ),
            ),
          IconButton(
            tooltip: '${unit[0].toUpperCase()}${unit.substring(1)} sau',
            visualDensity: VisualDensity.compact,
            onPressed: canNext ? onNext : null,
            icon: Icon(
              Icons.chevron_right_rounded,
              color: canNext
                  ? NutritionPalette.textPrimaryOf(context)
                  : NutritionPalette.textSecondaryOf(context).withValues(alpha: 0.35),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Empty State
// ---------------------------------------------------------------------------

class _StatsEmptyCard extends StatelessWidget {
  const _StatsEmptyCard({required this.onAddFood});

  final VoidCallback onAddFood;

  @override
  Widget build(BuildContext context) {
    return NutritionWhiteCard(
      padding: const EdgeInsets.fromLTRB(20, 26, 20, 22),
      child: Column(
        children: [
          Container(
            width: 78,
            height: 78,
            decoration: BoxDecoration(
              color: NutritionPalette.mintSurfaceOf(context),
              shape: BoxShape.circle,
              border: Border.all(
                color: NutritionPalette.emerald.withValues(alpha: 0.25),
                width: 1.5,
              ),
            ),
            child: const Icon(
              Icons.rice_bowl_rounded,
              size: 38,
              color: NutritionPalette.emeraldDeep,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'Chưa có bữa ăn trong ngày này',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 15.5,
              fontWeight: FontWeight.w800,
              color: NutritionPalette.textPrimaryOf(context),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Ghi nhận món ăn để xem donut calo, cân bằng Protein/Carb/Fat và theo dõi đường, muối, chất xơ.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12.5,
              height: 1.45,
              color: NutritionPalette.textSecondaryOf(context),
            ),
          ),
          const SizedBox(height: 18),
          Container(
            width: double.infinity,
            height: 44,
            decoration: BoxDecoration(
              gradient: NutritionPalette.emeraldButtonGradient,
              borderRadius: BorderRadius.circular(14),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x28047857),
                  blurRadius: 12,
                  offset: Offset(0, 4),
                ),
              ],
            ),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: onAddFood,
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.add_rounded, size: 20, color: Colors.white),
                    SizedBox(width: 6),
                    Text(
                      'Thêm món ăn',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// 1. Calorie Donut Card (Day & Period average)
// ---------------------------------------------------------------------------

class _CalorieDonutCard extends StatelessWidget {
  const _CalorieDonutCard({
    required this.title,
    required this.subtitle,
    required this.calories,
    required this.goal,
    required this.averageMode,
    this.footerStats = const [],
  });

  final String title;
  final String subtitle;
  final int calories;
  final int goal;
  final bool averageMode;
  final List<_StatPill> footerStats;

  @override
  Widget build(BuildContext context) {
    final progress = goal > 0 ? (calories / goal).clamp(0.0, 1.0) : 0.0;
    final pct = goal > 0 ? (calories * 100 / goal).round() : 0;
    final diff = calories - goal;
    final statusColor = _calorieStatusColor(calories, goal);
    final statusLabel = _calorieStatusLabel(calories, goal);
    final ringEnd = statusColor == NutritionPalette.emerald
        ? NutritionPalette.teal
        : statusColor;

    final diffText = goal <= 0
        ? 'Chưa đặt mục tiêu'
        : diff > 0
            ? 'Vượt +$diff kcal${averageMode ? '/ngày' : ''}'
            : diff == 0
                ? 'Đúng mục tiêu'
                : 'Còn ${diff.abs()} kcal${averageMode ? '/ngày' : ''}';

    return NutritionWhiteCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          NutritionSectionHeader(
            title: title,
            subtitle: subtitle,
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              NutritionCircularRing(
                progress: progress,
                size: 120,
                strokeWidth: 13,
                color: statusColor,
                endColor: ringEnd,
                trackColor: statusColor.withValues(alpha: 0.14),
                center: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: NutritionAnimatedInt(
                          value: calories,
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            color: NutritionPalette.textPrimaryOf(context),
                            letterSpacing: -0.4,
                          ),
                        ),
                      ),
                      Text(
                        'kcal',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: NutritionPalette.textSecondaryOf(context),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: statusColor.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        statusLabel,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: statusColor,
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    _MiniInfoRow(
                      label: 'Hoàn thành',
                      value: '$pct%',
                      valueColor: statusColor,
                    ),
                    const SizedBox(height: 6),
                    _MiniInfoRow(
                      label: 'Mục tiêu',
                      value: '$goal kcal',
                    ),
                    const SizedBox(height: 6),
                    _MiniInfoRow(
                      label: 'Chênh lệch',
                      value: diffText,
                      valueColor: diff > 0
                          ? statusColor
                          : NutritionPalette.textPrimaryOf(context),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (footerStats.isNotEmpty) ...[
            const SizedBox(height: 14),
            const Divider(height: 1, color: NutritionPalette.divider),
            const SizedBox(height: 12),
            Row(
              children: [
                for (var i = 0; i < footerStats.length; i++) ...[
                  if (i > 0)
                    Container(
                      width: 1,
                      height: 28,
                      color: NutritionPalette.dividerOf(context),
                    ),
                  Expanded(child: footerStats[i]),
                ],
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _MiniInfoRow extends StatelessWidget {
  const _MiniInfoRow({
    required this.label,
    required this.value,
    this.valueColor,
  });

  final String label;
  final String value;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    final resolvedValueColor = valueColor ?? NutritionPalette.textPrimaryOf(context);
    return Row(
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            color: NutritionPalette.textSecondaryOf(context),
          ),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.right,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: resolvedValueColor,
            ),
          ),
        ),
      ],
    );
  }
}

class _StatPill extends StatelessWidget {
  const _StatPill({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Column(
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              maxLines: 1,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 10.5,
              color: NutritionPalette.textSecondaryOf(context),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// 2. Macro Breakdown Card (Donut % energy + 3 Circular Rings)
// ---------------------------------------------------------------------------

class _MacroBreakdownCard extends StatelessWidget {
  const _MacroBreakdownCard({
    required this.title,
    required this.dietLabel,
    required this.proteinG,
    required this.carbsG,
    required this.fatG,
    required this.proteinPct,
    required this.carbsPct,
    required this.fatPct,
    required this.targets,
    required this.isAverage,
  });

  final String title;
  final String dietLabel;
  final double proteinG;
  final double carbsG;
  final double fatG;
  final double proteinPct;
  final double carbsPct;
  final double fatPct;
  final MacroTargets targets;
  final bool isAverage;

  @override
  Widget build(BuildContext context) {
    return NutritionWhiteCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: NutritionPalette.textPrimaryOf(context),
                    letterSpacing: -0.2,
                  ),
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: NutritionPalette.mintSurfaceOf(context),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: NutritionPalette.emerald.withValues(alpha: 0.2),
                  ),
                ),
                child: Text(
                  dietLabel,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: NutritionPalette.emeraldDeep,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              NutritionDonutChart(
                size: 108,
                strokeWidth: 13,
                segments: [
                  (value: proteinPct, color: NutritionPalette.protein),
                  (value: carbsPct, color: NutritionPalette.carb),
                  (value: fatPct, color: NutritionPalette.fat),
                ],
                center: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      isAverage ? 'TB/ngày' : 'Tỷ lệ',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        color: NutritionPalette.textSecondaryOf(context),
                      ),
                    ),
                    Text(
                      'P/C/F',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: NutritionPalette.textPrimaryOf(context),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  children: [
                    _MacroLegendRow(
                      color: NutritionPalette.protein,
                      label: 'Protein',
                      grams: proteinG,
                      percent: proteinPct,
                    ),
                    const SizedBox(height: 10),
                    _MacroLegendRow(
                      color: NutritionPalette.carb,
                      label: 'Carb',
                      grams: carbsG,
                      percent: carbsPct,
                    ),
                    const SizedBox(height: 10),
                    _MacroLegendRow(
                      color: NutritionPalette.fat,
                      label: 'Fat',
                      grams: fatG,
                      percent: fatPct,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          const Divider(height: 1, color: NutritionPalette.divider),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _MacroRingTile(
                  label: 'Protein',
                  actual: proteinG,
                  target: targets.proteinG,
                  color: NutritionPalette.protein,
                  tint: NutritionPalette.proteinTint,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _MacroRingTile(
                  label: 'Carb',
                  actual: carbsG,
                  target: targets.carbsG,
                  color: NutritionPalette.carb,
                  tint: NutritionPalette.carbTint,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _MacroRingTile(
                  label: 'Fat',
                  actual: fatG,
                  target: targets.fatG,
                  color: NutritionPalette.fat,
                  tint: NutritionPalette.fatTint,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MacroLegendRow extends StatelessWidget {
  const _MacroLegendRow({
    required this.color,
    required this.label,
    required this.grams,
    required this.percent,
  });

  final Color color;
  final String label;
  final double grams;
  final double percent;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 9,
          height: 9,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: NutritionPalette.textSecondaryOf(context),
            ),
          ),
        ),
        Text(
          '${formatGrams(grams)}g',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: NutritionPalette.textSecondaryOf(context),
          ),
        ),
        const SizedBox(width: 6),
        SizedBox(
          width: 34,
          child: Text(
            '${(percent * 100).round()}%',
            textAlign: TextAlign.right,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
        ),
      ],
    );
  }
}

class _MacroRingTile extends StatelessWidget {
  const _MacroRingTile({
    required this.label,
    required this.actual,
    required this.target,
    required this.color,
    required this.tint,
  });

  final String label;
  final double actual;
  final int target;
  final Color color;
  final Color tint;

  @override
  Widget build(BuildContext context) {
    final safeTarget = target > 0 ? target : 1;
    final ratio = actual / safeTarget;
    final progress = ratio.clamp(0.0, 1.0);
    final pct = (ratio * 100).round();
    final isOver = ratio > 1.15;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
      decoration: BoxDecoration(
        color: tint.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isOver
              ? NutritionPalette.warn.withValues(alpha: 0.65)
              : color.withValues(alpha: 0.16),
        ),
      ),
      child: Column(
        children: [
          NutritionCircularRing(
            progress: progress,
            size: 56,
            strokeWidth: 6.5,
            color: isOver ? NutritionPalette.warn : color,
            trackColor: color.withValues(alpha: 0.16),
            center: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                '$pct%',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                  color: isOver
                      ? NutritionPalette.warn
                      : NutritionPalette.textPrimaryOf(context),
                ),
              ),
            ),
          ),
          const SizedBox(height: 7),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              '${formatGrams(actual)}/$target g',
              maxLines: 1,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: NutritionPalette.textSecondaryOf(context),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// 3. Day meal slot distribution & Actual vs Goal comparison
// ---------------------------------------------------------------------------

class _MealSlotDistributionCard extends StatelessWidget {
  const _MealSlotDistributionCard({
    required this.nutrition,
    required this.totalCalories,
    required this.calorieGoal,
  });

  final NutritionRepository nutrition;
  final int totalCalories;
  final int calorieGoal;

  @override
  Widget build(BuildContext context) {
    final statusColor = _calorieStatusColor(totalCalories, calorieGoal);
    final goalRatio =
        calorieGoal > 0 ? (totalCalories / calorieGoal).clamp(0.0, 1.0) : 0.0;
    final disableAnim = MediaQuery.disableAnimationsOf(context);

    return NutritionWhiteCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Calo theo bữa ăn',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: NutritionPalette.textPrimaryOf(context),
                    letterSpacing: -0.2,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  'Mục tiêu $calorieGoal kcal',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: NutritionPalette.textSecondaryOf(context),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          // Actual vs Goal comparison bar
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: NutritionPalette.backgroundOf(context),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: NutritionPalette.cardBorderOf(context)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Thực tế vs Mục tiêu',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: NutritionPalette.textSecondaryOf(context),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        '$totalCalories / $calorieGoal kcal',
                        textAlign: TextAlign.right,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: statusColor,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: SizedBox(
                    height: 10,
                    child: Stack(
                      children: [
                        Container(color: NutritionPalette.cardBorderOf(context)),
                        FractionallySizedBox(
                          widthFactor: goalRatio,
                          child: AnimatedContainer(
                            duration: disableAnim
                                ? Duration.zero
                                : const Duration(milliseconds: 500),
                            curve: Curves.easeOutCubic,
                            decoration: BoxDecoration(
                              color: statusColor,
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          _SlotStackedBar(nutrition: nutrition, total: totalCalories),
          const SizedBox(height: 12),
          for (final slot in MealSlot.values) ...[
            _SlotDetailRow(
              slot: slot,
              calories: nutrition.mealCalories(slot),
              total: totalCalories,
            ),
            if (slot != MealSlot.values.last) const SizedBox(height: 10),
          ],
        ],
      ),
    );
  }
}

class _SlotStackedBar extends StatelessWidget {
  const _SlotStackedBar({required this.nutrition, required this.total});

  final NutritionRepository nutrition;
  final int total;

  @override
  Widget build(BuildContext context) {
    final parts = <Widget>[];
    if (total > 0) {
      for (final slot in MealSlot.values) {
        final kcal = nutrition.mealCalories(slot);
        if (kcal <= 0) continue;
        if (parts.isNotEmpty) parts.add(const SizedBox(width: 3));
        parts.add(
          Expanded(
            flex: kcal,
            child: Container(color: nutritionSlotColor(slot)),
          ),
        );
      }
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: SizedBox(
        height: 12,
        child: parts.isEmpty
            ? Container(color: NutritionPalette.cardBorderOf(context))
            : Row(children: parts),
      ),
    );
  }
}

class _SlotDetailRow extends StatelessWidget {
  const _SlotDetailRow({
    required this.slot,
    required this.calories,
    required this.total,
  });

  final MealSlot slot;
  final int calories;
  final int total;

  @override
  Widget build(BuildContext context) {
    final color = nutritionSlotColor(slot);
    final tint = nutritionSlotTint(slot);
    final pct = total > 0 ? (calories * 100 / total).round() : 0;

    return Row(
      children: [
        Container(
          width: 30,
          height: 30,
          decoration: BoxDecoration(
            color: tint,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(nutritionSlotIcon(slot), size: 16, color: color),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      slot.label,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: NutritionPalette.textPrimaryOf(context),
                      ),
                    ),
                  ),
                  Text(
                    '$calories kcal',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      color: NutritionPalette.textPrimaryOf(context),
                    ),
                  ),
                  const SizedBox(width: 6),
                  SizedBox(
                    width: 34,
                    child: Text(
                      '$pct%',
                      textAlign: TextAlign.right,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: color,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 5),
              ClipRRect(
                borderRadius: BorderRadius.circular(5),
                child: SizedBox(
                  height: 5,
                  child: LinearProgressIndicator(
                    value: total > 0 ? (calories / total).clamp(0.0, 1.0) : 0,
                    backgroundColor: tint,
                    valueColor: AlwaysStoppedAnimation<Color>(color),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// 4. Period Calorie Bar Chart (7d / 30d)
// ---------------------------------------------------------------------------

class _CaloriePeriodChartCard extends StatefulWidget {
  const _CaloriePeriodChartCard({
    required this.data,
    required this.goal,
    required this.days,
    required this.selectedDay,
    required this.onSelectDay,
  });

  final List<DayNutrition> data;
  final int goal;
  final int days;
  final DateTime selectedDay;
  final ValueChanged<DateTime> onSelectDay;

  @override
  State<_CaloriePeriodChartCard> createState() =>
      _CaloriePeriodChartCardState();
}

class _CaloriePeriodChartCardState extends State<_CaloriePeriodChartCard> {
  DateTime? _tappedDay;

  @override
  Widget build(BuildContext context) {
    final compact = widget.days > 7;
    final data = widget.data;
    final goal = widget.goal;
    final withData = data.where((d) => d.calories > 0).toList();

    var maxValue = goal;
    for (final d in data) {
      if (d.calories > maxValue) maxValue = d.calories;
    }
    if (maxValue <= 0) maxValue = 1;

    final activeDay = _tappedDay ?? widget.selectedDay;
    DayNutrition? activeItem;
    for (final d in data) {
      if (d.day == activeDay) {
        activeItem = d;
        break;
      }
    }

    const chartHeight = 118.0;
    const labelArea = 22.0;
    final lineBottom = labelArea + chartHeight * (goal / maxValue);

    return NutritionWhiteCard(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          NutritionSectionHeader(
            title: compact ? 'Biểu đồ calo 30 ngày' : 'Biểu đồ calo 7 ngày',
            subtitle: withData.isEmpty
                ? 'Chưa có dữ liệu'
                : 'Chạm vào cột để xem chi tiết từng ngày',
          ),
          if (activeItem != null) ...[
            const SizedBox(height: 10),
            _SelectedDayBanner(
              day: activeItem.day,
              valueText: '${activeItem.calories} kcal',
              targetText: goal > 0
                  ? (activeItem.calories == 0
                      ? 'Chưa ghi nhận'
                      : activeItem.calories > goal
                          ? 'Vượt +${activeItem.calories - goal} kcal'
                          : 'Còn ${goal - activeItem.calories} kcal')
                  : '',
              color: activeItem.calories == 0
                  ? NutritionPalette.textSecondaryOf(context)
                  : _calorieStatusColor(activeItem.calories, goal),
            ),
          ],
          const SizedBox(height: 14),
          SizedBox(
            height: chartHeight + 52,
            child: Stack(
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    for (var i = 0; i < data.length; i++)
                      Expanded(
                        child: _AnimatedBar(
                          value: data[i].calories.toDouble(),
                          maxValue: maxValue.toDouble(),
                          chartHeight: chartHeight,
                          color: data[i].calories <= 0
                              ? NutritionPalette.cardBorderOf(context)
                              : _calorieStatusColor(data[i].calories, goal),
                          hasData: data[i].calories > 0,
                          compact: compact,
                          selected: data[i].day == activeDay,
                          topText: !compact && data[i].calories > 0
                              ? '${data[i].calories}'
                              : null,
                          label: compact
                              ? ((data.length - 1 - i) % 5 == 0
                                  ? '${data[i].day.day}'
                                  : '')
                              : _weekdaysShort[data[i].day.weekday - 1],
                          onTap: () {
                            HapticFeedback.selectionClick();
                            setState(() => _tappedDay = data[i].day);
                            widget.onSelectDay(data[i].day);
                          },
                        ),
                      ),
                  ],
                ),
                if (goal > 0)
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: lineBottom,
                    child: IgnorePointer(
                      child: CustomPaint(
                        size: const Size(double.infinity, 1),
                        painter: _DashedLinePainter(
                          color: NutritionPalette.textSecondaryOf(context)
                              .withValues(alpha: 0.55),
                        ),
                      ),
                    ),
                  ),
                if (goal > 0)
                  Positioned(
                    left: 0,
                    bottom: lineBottom + 3,
                    child: IgnorePointer(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 1.5,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.9),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(
                            color: NutritionPalette.cardBorderOf(context),
                            width: 0.8,
                          ),
                        ),
                        child: Text(
                          'Mục tiêu $goal',
                          style: TextStyle(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w800,
                            color: NutritionPalette.textSecondaryOf(context),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          const Wrap(
            spacing: 12,
            runSpacing: 4,
            children: [
              _LegendDot(
                color: NutritionPalette.emerald,
                label: 'Đạt mục tiêu',
              ),
              _LegendDot(
                color: NutritionPalette.warn,
                label: 'Chú ý (101–115% / thấp)',
              ),
              _LegendDot(
                color: NutritionPalette.overLimit,
                label: 'Vượt ngưỡng (>115%)',
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SelectedDayBanner extends StatelessWidget {
  const _SelectedDayBanner({
    required this.day,
    required this.valueText,
    required this.targetText,
    required this.color,
  });

  final DateTime day;
  final String valueText;
  final String targetText;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Row(
        children: [
          Icon(Icons.event_note_rounded, size: 15, color: color),
          const SizedBox(width: 6),
          Text(
            formatShortDay(day),
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: NutritionPalette.textPrimaryOf(context),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            valueText,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
          if (targetText.isNotEmpty) ...[
            const Spacer(),
            Flexible(
              child: Text(
                targetText,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: NutritionPalette.textSecondaryOf(context),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w600,
            color: NutritionPalette.textSecondaryOf(context),
          ),
        ),
      ],
    );
  }
}

class _AnimatedBar extends StatelessWidget {
  const _AnimatedBar({
    required this.value,
    required this.maxValue,
    required this.chartHeight,
    required this.color,
    required this.hasData,
    required this.compact,
    required this.selected,
    required this.label,
    required this.onTap,
    this.topText,
  });

  final double value;
  final double maxValue;
  final double chartHeight;
  final Color color;
  final bool hasData;
  final bool compact;
  final bool selected;
  final String? topText;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final disableAnim = MediaQuery.disableAnimationsOf(context);
    final safeMax = maxValue <= 0 ? 1.0 : maxValue;
    final targetHeight = (!hasData || value <= 0)
        ? 4.0
        : (chartHeight * value / safeMax).clamp(6.0, chartHeight);

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          if (topText != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 3),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  topText!,
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: 9.5,
                    fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                    color: selected
                        ? NutritionPalette.textPrimaryOf(context)
                        : NutritionPalette.textSecondaryOf(context),
                  ),
                ),
              ),
            ),
          AnimatedContainer(
            duration: disableAnim
                ? Duration.zero
                : const Duration(milliseconds: 420),
            curve: Curves.easeOutCubic,
            width: compact ? 5.5 : 20,
            height: targetHeight,
            decoration: BoxDecoration(
              color: (!hasData || value <= 0)
                  ? NutritionPalette.cardBorderOf(context)
                  : color.withValues(alpha: selected ? 1.0 : 0.68),
              borderRadius: BorderRadius.circular(compact ? 3 : 7),
              border: selected && hasData
                  ? Border.all(
                      color: NutritionPalette.textPrimaryOf(context).withValues(alpha: 0.2),
                      width: 1,
                    )
                  : null,
            ),
          ),
          const SizedBox(height: 6),
          SizedBox(
            height: 16,
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: compact ? 0 : 5,
                    vertical: 1,
                  ),
                  decoration: BoxDecoration(
                    color: selected && !compact
                        ? color.withValues(alpha: 0.14)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(7),
                  ),
                  child: Text(
                    label,
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: compact ? 8.5 : 10.5,
                      fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                      color: selected
                          ? NutritionPalette.textPrimaryOf(context)
                          : NutritionPalette.textSecondaryOf(context),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DashedLinePainter extends CustomPainter {
  const _DashedLinePainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.2;
    const dash = 5.0;
    const gap = 4.0;
    var x = 0.0;
    while (x < size.width) {
      canvas.drawLine(
        Offset(x, 0),
        Offset(math.min(x + dash, size.width), 0),
        paint,
      );
      x += dash + gap;
    }
  }

  @override
  bool shouldRepaint(covariant _DashedLinePainter oldDelegate) =>
      oldDelegate.color != color;
}

// ---------------------------------------------------------------------------
// 5. Fiber, Sugar & Sodium (Day Card + Friendly Warning Banner + Trend Card)
// ---------------------------------------------------------------------------

class _SodiumWarningBanner extends StatelessWidget {
  const _SodiumWarningBanner({
    required this.sodiumMg,
    required this.limitMg,
    this.isPeriod = false,
    this.highDays = 0,
    this.loggedDays = 0,
    this.isAverageOver = false,
  });

  final double sodiumMg;
  final double limitMg;
  final bool isPeriod;
  final int highDays;
  final int loggedDays;
  final bool isAverageOver;

  @override
  Widget build(BuildContext context) {
    final title = isPeriod
        ? (isAverageOver
            ? 'Natri trung bình đang hơi cao'
            : 'Có $highDays/$loggedDays ngày natri cao')
        : 'Hôm nay lượng natri hơi cao một chút';

    final body = isPeriod
        ? (isAverageOver
            ? 'Trung bình khoảng ${sodiumMg.round()} mg/ngày so với mức khuyến nghị ${limitMg.round()} mg/ngày.'
            : 'Cao nhất khoảng ${sodiumMg.round()} mg so với mức khuyến nghị ${limitMg.round()} mg/ngày.')
        : 'Bạn đã nạp khoảng ${sodiumMg.round()} mg natri (khuyến nghị ≤ ${limitMg.round()} mg/ngày).';

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFBEB),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: const Color(0xFFF59E0B),
          width: 1.2,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: const Color(0xFFF59E0B).withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: const Icon(
                  Icons.water_drop_outlined,
                  size: 19,
                  color: Color(0xFFD97706),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF92400E),
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      body,
                      style: const TextStyle(
                        fontSize: 12,
                        height: 1.38,
                        color: Color(0xFF78350F),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          const Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              _TipChip(
                icon: Icons.local_drink_rounded,
                text: 'Uống thêm nước lọc',
              ),
              _TipChip(
                icon: Icons.soup_kitchen_rounded,
                text: 'Ưu tiên món luộc/hấp',
              ),
              _TipChip(
                icon: Icons.do_not_disturb_on_outlined,
                text: 'Giảm nước chấm',
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _TipChip extends StatelessWidget {
  const _TipChip({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: const Color(0xFFF59E0B).withValues(alpha: 0.35),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: const Color(0xFFD97706)),
          const SizedBox(width: 4),
          Text(
            text,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: Color(0xFF78350F),
            ),
          ),
        ],
      ),
    );
  }
}

class _MicroDayCard extends StatelessWidget {
  const _MicroDayCard({required this.summary, required this.limits});

  final NutritionSummary summary;
  final NutritionLimits limits;

  @override
  Widget build(BuildContext context) {
    final sodiumOver = summary.sodium > limits.sodiumMaxMg;

    return NutritionWhiteCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const NutritionSectionHeader(
            title: 'Chất xơ, Đường & Natri',
            subtitle: 'So sánh với mức khuyến nghị hằng ngày',
          ),
          if (sodiumOver) ...[
            const SizedBox(height: 12),
            _SodiumWarningBanner(
              sodiumMg: summary.sodium,
              limitMg: limits.sodiumMaxMg,
            ),
          ],
          const SizedBox(height: 14),
          _MicroLimitRow(
            label: 'Chất xơ',
            value: summary.fiber,
            limit: limits.fiberMinG,
            isMax: false,
            unit: 'g',
            icon: Icons.eco_rounded,
          ),
          const SizedBox(height: 12),
          _MicroLimitRow(
            label: 'Đường',
            value: summary.sugar,
            limit: limits.sugarMaxG,
            isMax: true,
            unit: 'g',
            icon: Icons.icecream_outlined,
          ),
          const SizedBox(height: 12),
          _MicroLimitRow(
            label: 'Natri (Muối)',
            value: summary.sodium,
            limit: limits.sodiumMaxMg,
            isMax: true,
            unit: 'mg',
            icon: Icons.grain_rounded,
            note: '≈ ${formatGrams(summary.salt)} / ≤ ${formatGrams(limits.saltMaxG)} g muối',
          ),
          const SizedBox(height: 12),
          Text(
            'Đường gồm cả đường tự nhiên (trái cây, sữa). Muối quy đổi từ natri (muối = natri × 2,5).',
            style: TextStyle(
              fontSize: 10.5,
              height: 1.35,
              color: NutritionPalette.textSecondaryOf(context),
            ),
          ),
        ],
      ),
    );
  }
}

class _MicroLimitRow extends StatelessWidget {
  const _MicroLimitRow({
    required this.label,
    required this.value,
    required this.limit,
    required this.isMax,
    required this.unit,
    required this.icon,
    this.note,
  });

  final String label;
  final double value;
  final double limit;
  final bool isMax;
  final String unit;
  final IconData icon;
  final String? note;

  @override
  Widget build(BuildContext context) {
    final safeLimit = limit <= 0 ? 1.0 : limit;
    final ratio = (value / safeLimit).clamp(0.0, 1.0);
    final pct = (value / safeLimit * 100).round();
    final statusColor = NutritionPalette.statusColor(
      value: value,
      target: limit,
      isMax: isMax,
    );

    final String statusText;
    if (isMax) {
      if (value > limit) {
        statusText = 'Vượt mức';
      } else if (value >= limit * 0.85) {
        statusText = 'Gần ngưỡng';
      } else {
        statusText = 'Trong mức';
      }
    } else {
      if (value >= limit) {
        statusText = 'Đạt';
      } else if (value >= limit * 0.70) {
        statusText = 'Gần đạt';
      } else {
        statusText = 'Còn thiếu';
      }
    }

    return Container(
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: NutritionPalette.backgroundOf(context),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: NutritionPalette.cardBorderOf(context)),
      ),
      child: Row(
        children: [
          NutritionCircularRing(
            progress: ratio,
            size: 46,
            strokeWidth: 5,
            color: statusColor,
            trackColor: statusColor.withValues(alpha: 0.14),
            center: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                '$pct%',
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  color: statusColor,
                ),
              ),
            ),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(icon, size: 14, color: statusColor),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: NutritionPalette.textPrimaryOf(context),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 1.5,
                      ),
                      decoration: BoxDecoration(
                        color: statusColor.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(7),
                      ),
                      child: Text(
                        statusText,
                        style: TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w800,
                          color: statusColor,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 5),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    '${_fmtMetric(value)} / ${isMax ? '≤' : '≥'} ${_fmtMetric(limit)} $unit',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      color: NutritionPalette.textPrimaryOf(context),
                    ),
                  ),
                ),
                const SizedBox(height: 5),
                ClipRRect(
                  borderRadius: BorderRadius.circular(5),
                  child: LinearProgressIndicator(
                    value: ratio,
                    minHeight: 6,
                    backgroundColor: statusColor.withValues(alpha: 0.14),
                    valueColor: AlwaysStoppedAnimation<Color>(statusColor),
                  ),
                ),
                if (note != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    note!,
                    style: TextStyle(
                      fontSize: 10.5,
                      color: NutritionPalette.textSecondaryOf(context),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MetricDef {
  const _MetricDef({
    required this.label,
    required this.unit,
    required this.color,
    required this.isMax,
    required this.value,
    required this.limit,
  });

  final String label;
  final String unit;
  final Color color;
  final bool isMax;
  final double Function(DayNutrition d) value;
  final double Function(NutritionLimits l) limit;
}

final List<_MetricDef> _metricDefs = [
  _MetricDef(
    label: 'Đường',
    unit: 'g',
    color: const Color(0xFFEC4899),
    isMax: true,
    value: (d) => d.sugar,
    limit: (l) => l.sugarMaxG,
  ),
  _MetricDef(
    label: 'Muối / Natri',
    unit: 'g',
    color: NutritionPalette.purple,
    isMax: true,
    value: (d) => d.salt,
    limit: (l) => l.saltMaxG,
  ),
  _MetricDef(
    label: 'Chất xơ',
    unit: 'g',
    color: NutritionPalette.emerald,
    isMax: false,
    value: (d) => d.fiber,
    limit: (l) => l.fiberMinG,
  ),
  _MetricDef(
    label: 'Đạm',
    unit: 'g',
    color: NutritionPalette.protein,
    isMax: false,
    value: (d) => d.protein,
    limit: (l) => l.proteinMinG,
  ),
  _MetricDef(
    label: 'Carb',
    unit: 'g',
    color: NutritionPalette.carb,
    isMax: true,
    value: (d) => d.carbs,
    limit: (l) => l.carbsMaxG,
  ),
  _MetricDef(
    label: 'Béo',
    unit: 'g',
    color: NutritionPalette.fat,
    isMax: true,
    value: (d) => d.fat,
    limit: (l) => l.fatMaxG,
  ),
];

class _NutrientChartCard extends StatefulWidget {
  const _NutrientChartCard({
    required this.data,
    required this.limits,
    required this.days,
    required this.selectedDay,
    required this.onSelectDay,
  });

  final List<DayNutrition> data;
  final NutritionLimits limits;
  final int days;
  final DateTime selectedDay;
  final ValueChanged<DateTime> onSelectDay;

  @override
  State<_NutrientChartCard> createState() => _NutrientChartCardState();
}

class _NutrientChartCardState extends State<_NutrientChartCard> {
  int _metric = 0;
  DateTime? _tappedDay;

  @override
  Widget build(BuildContext context) {
    final def = _metricDefs[_metric];
    final limit = def.limit(widget.limits);
    final compact = widget.days > 7;
    final data = widget.data;
    final logged = data.where((d) => d.hasData && d.calories > 0).toList();
    final average = logged.isEmpty
        ? 0.0
        : logged.fold<double>(0, (a, d) => a + def.value(d)) / logged.length;
    bool isBad(double v) => def.isMax ? v > limit : v < limit;
    final badDays = logged.where((d) => isBad(def.value(d))).length;
    final okDays = logged.length - badDays;

    var maxValue = limit;
    for (final d in data) {
      final v = def.value(d);
      if (v > maxValue) maxValue = v;
    }
    if (maxValue <= 0) maxValue = 1;

    final activeDay = _tappedDay ?? widget.selectedDay;
    const chartHeight = 112.0;
    const labelArea = 22.0;
    final lineBottom = labelArea + chartHeight * (limit / maxValue);

    return NutritionWhiteCard(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          NutritionSectionHeader(
            title: 'Đường, Muối & Chất xơ',
            subtitle: logged.isEmpty
                ? 'Chưa có dữ liệu'
                : 'Xu hướng theo ngày · chạm cột để xem',
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (var i = 0; i < _metricDefs.length; i++)
                ChoiceChip(
                  label: Text(_metricDefs[i].label),
                  selected: i == _metric,
                  showCheckmark: false,
                  visualDensity: VisualDensity.compact,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  backgroundColor: NutritionPalette.backgroundOf(context),
                  selectedColor: _metricDefs[i].color.withValues(alpha: 0.16),
                  side: BorderSide(
                    color: i == _metric
                        ? _metricDefs[i].color.withValues(alpha: 0.5)
                        : NutritionPalette.cardBorderOf(context),
                  ),
                  labelStyle: TextStyle(
                    fontSize: 11.5,
                    fontWeight:
                        i == _metric ? FontWeight.w800 : FontWeight.w600,
                    color: i == _metric
                        ? NutritionPalette.textPrimaryOf(context)
                        : NutritionPalette.textSecondaryOf(context),
                  ),
                  onSelected: (_) => setState(() => _metric = i),
                ),
            ],
          ),
          const SizedBox(height: 14),
          SizedBox(
            height: chartHeight + 52,
            child: Stack(
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    for (var i = 0; i < data.length; i++)
                      Expanded(
                        child: _AnimatedBar(
                          value: def.value(data[i]),
                          maxValue: maxValue,
                          chartHeight: chartHeight,
                          color: !data[i].hasData
                              ? NutritionPalette.cardBorderOf(context)
                              : (isBad(def.value(data[i]))
                                  ? NutritionPalette.warn
                                  : def.color),
                          hasData: data[i].hasData && def.value(data[i]) > 0,
                          compact: compact,
                          selected: data[i].day == activeDay,
                          topText: !compact &&
                                  data[i].hasData &&
                                  def.value(data[i]) > 0
                              ? _fmtMetric(def.value(data[i]))
                              : null,
                          label: compact
                              ? ((data.length - 1 - i) % 5 == 0
                                  ? '${data[i].day.day}'
                                  : '')
                              : _weekdaysShort[data[i].day.weekday - 1],
                          onTap: () {
                            HapticFeedback.selectionClick();
                            setState(() => _tappedDay = data[i].day);
                            widget.onSelectDay(data[i].day);
                          },
                        ),
                      ),
                  ],
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: lineBottom,
                  child: IgnorePointer(
                    child: CustomPaint(
                      size: const Size(double.infinity, 1),
                      painter: _DashedLinePainter(
                        color: NutritionPalette.textSecondaryOf(context)
                            .withValues(alpha: 0.55),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: 0,
                  bottom: lineBottom + 3,
                  child: IgnorePointer(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 1.5,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.9),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(
                          color: NutritionPalette.cardBorderOf(context),
                          width: 0.8,
                        ),
                      ),
                      child: Text(
                        '${def.isMax ? 'Tối đa' : 'Tối thiểu'} ${_fmtMetric(limit)} ${def.unit}',
                        style: TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w800,
                          color: NutritionPalette.textSecondaryOf(context),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          const Divider(height: 1, color: NutritionPalette.divider),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _StatPill(
                  label: 'Trung bình/ngày',
                  value: '${_fmtMetric(average)} ${def.unit}',
                  color: NutritionPalette.textPrimaryOf(context),
                ),
              ),
              Container(width: 1, height: 28, color: NutritionPalette.dividerOf(context)),
              Expanded(
                child: _StatPill(
                  label: def.isMax ? 'Trong mức' : 'Đạt mức',
                  value: '$okDays ngày',
                  color: NutritionPalette.emerald,
                ),
              ),
              Container(width: 1, height: 28, color: NutritionPalette.dividerOf(context)),
              Expanded(
                child: _StatPill(
                  label: def.isMax ? 'Vượt mức' : 'Còn thiếu',
                  value: '$badDays ngày',
                  color: badDays > 0
                      ? NutritionPalette.warn
                      : NutritionPalette.textPrimaryOf(context),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Muối quy đổi từ natri (muối = natri × 2,5). Cột cam là ngày vượt mức (hoặc thiếu).',
            style: TextStyle(
              fontSize: 10.5,
              color: NutritionPalette.textSecondaryOf(context),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// 6. Analysis & Suggestions Card
// ---------------------------------------------------------------------------

class _AnalysisCard extends StatelessWidget {
  const _AnalysisCard({
    required this.report,
    required this.loaded,
    required this.nutrition,
    required this.limits,
    required this.days,
    required this.onPickFood,
  });

  final NutritionReport report;
  final bool loaded;
  final NutritionRepository nutrition;
  final NutritionLimits limits;
  final int days;
  final void Function(SuggestedFood food) onPickFood;

  @override
  Widget build(BuildContext context) {
    final insights = loaded
        ? NutritionInsights.analyze(
            report: report,
            limits: limits,
            ingredients: nutrition.ingredients,
            catalog: nutrition.catalog,
          )
        : const <NutritionInsight>[];

    final period = days == 1 ? 'Hôm nay' : (days == 7 ? '7 ngày' : '30 ngày');

    return NutritionWhiteCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: NutritionPalette.mintSurfaceOf(context),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.insights_rounded,
                  size: 18,
                  color: NutritionPalette.emeraldDeep,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Phân tích & gợi ý',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: NutritionPalette.textPrimaryOf(context),
                    letterSpacing: -0.2,
                  ),
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: NutritionPalette.backgroundOf(context),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: NutritionPalette.cardBorderOf(context)),
                ),
                child: Text(
                  period,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: NutritionPalette.textSecondaryOf(context),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (!loaded)
            const NutritionSkeletonList(count: 2, itemHeight: 68)
          else
            for (var i = 0; i < insights.length; i++) ...[
              if (i > 0) const SizedBox(height: 10),
              _InsightTile(item: insights[i], onPick: onPickFood),
            ],
          const SizedBox(height: 10),
          Text(
            'Gợi ý chỉ mang tính tham khảo dựa trên số liệu ước tính, không thay thế tư vấn của chuyên gia dinh dưỡng.',
            style: TextStyle(
              fontSize: 10.5,
              color: NutritionPalette.textSecondaryOf(context),
            ),
          ),
        ],
      ),
    );
  }
}

class _InsightTile extends StatelessWidget {
  const _InsightTile({required this.item, required this.onPick});

  final NutritionInsight item;
  final void Function(SuggestedFood food) onPick;

  @override
  Widget build(BuildContext context) {
    final Color color;
    final IconData icon;
    switch (item.level) {
      case InsightLevel.good:
        color = NutritionPalette.emerald;
        icon = Icons.thumb_up_alt_rounded;
      case InsightLevel.info:
        color = NutritionPalette.carb;
        icon = Icons.lightbulb_rounded;
      case InsightLevel.warn:
        color = NutritionPalette.warn;
        icon = Icons.tips_and_updates_rounded;
    }

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, size: 17, color: color),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  item.title,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: NutritionPalette.textPrimaryOf(context),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          Text(
            item.message,
            style: TextStyle(
              fontSize: 12,
              height: 1.4,
              color: NutritionPalette.textPrimaryOf(context),
            ),
          ),
          if (item.foods.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              'Chạm để thêm vào giỏ:',
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
                color: NutritionPalette.textSecondaryOf(context),
              ),
            ),
            const SizedBox(height: 5),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final f in item.foods)
                  ActionChip(
                    avatar: Icon(Icons.add_rounded, size: 15, color: color),
                    label: Text(f.label),
                    visualDensity: VisualDensity.compact,
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    side: BorderSide(color: color.withValues(alpha: 0.28)),
                    labelStyle: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: NutritionPalette.textPrimaryOf(context),
                    ),
                    backgroundColor: Colors.white,
                    onPressed: () => onPick(f),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// 7. Water Stats Cards (Day & Period)
// ---------------------------------------------------------------------------

class _WaterDayStatsCard extends StatelessWidget {
  const _WaterDayStatsCard({required this.nutrition});

  final NutritionRepository nutrition;

  @override
  Widget build(BuildContext context) {
    final user = AuthScope.of(context, listen: false).currentUser;
    final appData = context.getInheritedWidgetOfExactType<AppScope>()?.notifier;
    final baseGoal = NutritionRepository.waterGoalFor(user?.weightKg ?? 55);
    final extraWorkoutMl = (appData != null && nutrition.isToday)
        ? CrossModuleIntelligenceEngine.fromScope(
            user: user,
            appData: appData,
          ).postWorkoutAdvice.extraWaterMl
        : 0;
    final goal = baseGoal + extraWorkoutMl;
    final ml = nutrition.waterMl;
    final progress = goal > 0 ? (ml / goal).clamp(0.0, 1.0).toDouble() : 0.0;
    final percent = goal > 0 ? (ml * 100 / goal).round() : 0;
    final remain = goal - ml;
    final glasses = (remain / 250).ceil();

    final tip = ml == 0
        ? 'Chưa ghi nhận ly nước nào. Uống một ly để bắt đầu nhé.'
        : remain <= 0
            ? 'Đã đạt mục tiêu nước hôm nay. Giữ nhịp này nhé!'
            : 'Còn thiếu ${formatLiters(remain)} L, khoảng $glasses ly nữa.';

    return NutritionWhiteCard(
      padding: const EdgeInsets.all(18),
      child: Row(
        children: [
          NutritionCircularRing(
            progress: progress,
            size: 74,
            strokeWidth: 8,
            color: NutritionPalette.hydration,
            endColor: NutritionPalette.hydrationDeep,
            trackColor: NutritionPalette.hydrationTint,
            center: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.water_drop_rounded,
                  size: 18,
                  color: NutritionPalette.hydration,
                ),
                Text(
                  '$percent%',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: NutritionPalette.hydrationDeep,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Nước uống',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: NutritionPalette.textPrimaryOf(context),
                        ),
                      ),
                    ),
                    Text(
                      '${formatLiters(ml)} / ${formatLiters(goal)} L',
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: NutritionPalette.hydrationDeep,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 7,
                    backgroundColor: NutritionPalette.hydrationTint,
                    valueColor: const AlwaysStoppedAnimation<Color>(
                      NutritionPalette.hydration,
                    ),
                  ),
                ),
                const SizedBox(height: 7),
                Text(
                  tip,
                  style: TextStyle(
                    fontSize: 11.5,
                    height: 1.35,
                    color: NutritionPalette.textSecondaryOf(context),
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

class _WaterChartCard extends StatefulWidget {
  const _WaterChartCard({
    required this.data,
    required this.days,
    required this.selectedDay,
    required this.onSelectDay,
  });

  final List<DayWater> data;
  final int days;
  final DateTime selectedDay;
  final ValueChanged<DateTime> onSelectDay;

  @override
  State<_WaterChartCard> createState() => _WaterChartCardState();
}

class _WaterChartCardState extends State<_WaterChartCard> {
  DateTime? _tappedDay;

  @override
  Widget build(BuildContext context) {
    final user = AuthScope.of(context, listen: false).currentUser;
    final goal = NutritionRepository.waterGoalFor(user?.weightKg ?? 55);
    final compact = widget.days > 7;
    final data = widget.data;
    final withData = data.where((d) => d.ml > 0).toList();
    final total = withData.fold<int>(0, (a, d) => a + d.ml);
    final average = withData.isEmpty ? 0 : (total / withData.length).round();
    final okDays = withData.where((d) => d.ml >= goal).length;

    var maxValue = goal;
    for (final d in data) {
      if (d.ml > maxValue) maxValue = d.ml;
    }
    if (maxValue <= 0) maxValue = 1;

    final activeDay = _tappedDay ?? widget.selectedDay;
    const chartHeight = 108.0;
    const labelArea = 22.0;
    final lineBottom = labelArea + chartHeight * (goal / maxValue);

    return NutritionWhiteCard(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: NutritionPalette.hydrationTint,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.water_drop_rounded,
                  color: NutritionPalette.hydration,
                  size: 18,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  compact ? 'Nước uống 30 ngày' : 'Nước uống 7 ngày',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: NutritionPalette.textPrimaryOf(context),
                  ),
                ),
              ),
              if (withData.isEmpty)
                Text(
                  'Chưa có dữ liệu',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: NutritionPalette.textSecondaryOf(context),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: chartHeight + 52,
            child: Stack(
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    for (var i = 0; i < data.length; i++)
                      Expanded(
                        child: _AnimatedBar(
                          value: data[i].ml.toDouble(),
                          maxValue: maxValue.toDouble(),
                          chartHeight: chartHeight,
                          color: data[i].ml >= goal
                              ? NutritionPalette.hydrationDeep
                              : NutritionPalette.hydration,
                          hasData: data[i].ml > 0,
                          compact: compact,
                          selected: data[i].day == activeDay,
                          topText: !compact && data[i].ml > 0
                              ? formatLiters(data[i].ml)
                              : null,
                          label: compact
                              ? ((data.length - 1 - i) % 5 == 0
                                  ? '${data[i].day.day}'
                                  : '')
                              : _weekdaysShort[data[i].day.weekday - 1],
                          onTap: () {
                            HapticFeedback.selectionClick();
                            setState(() => _tappedDay = data[i].day);
                            widget.onSelectDay(data[i].day);
                          },
                        ),
                      ),
                  ],
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: lineBottom,
                  child: IgnorePointer(
                    child: CustomPaint(
                      size: const Size(double.infinity, 1),
                      painter: _DashedLinePainter(
                        color: NutritionPalette.hydrationDeep
                            .withValues(alpha: 0.45),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: 0,
                  bottom: lineBottom + 3,
                  child: IgnorePointer(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 1.5,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.9),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(
                          color: NutritionPalette.cardBorderOf(context),
                          width: 0.8,
                        ),
                      ),
                      child: Text(
                        'Mục tiêu ${formatLiters(goal)} L',
                        style: const TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w800,
                          color: NutritionPalette.hydrationDeep,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          const Divider(height: 1, color: NutritionPalette.divider),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _StatPill(
                  label: 'Trung bình',
                  value: '${formatLiters(average)} L',
                  color: NutritionPalette.textPrimaryOf(context),
                ),
              ),
              Container(width: 1, height: 28, color: NutritionPalette.dividerOf(context)),
              Expanded(
                child: _StatPill(
                  label: 'Đạt mục tiêu',
                  value: '$okDays ngày',
                  color: NutritionPalette.hydrationDeep,
                ),
              ),
              Container(width: 1, height: 28, color: NutritionPalette.dividerOf(context)),
              Expanded(
                child: _StatPill(
                  label: 'Tổng cộng',
                  value: '${formatLiters(total)} L',
                  color: NutritionPalette.textPrimaryOf(context),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
