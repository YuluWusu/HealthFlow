import 'dart:io' show File;
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show HapticFeedback;

import '../../data/app_scope.dart';
import '../../data/auth_scope.dart';
import '../../data/nutrition_repository.dart';
import '../../features/meal_planner/screens/meal_planner_wizard_screen.dart';
import '../../models/meal_combo.dart';
import '../../models/nutrition.dart';
import '../../screens/entry_note_sheet.dart';
import '../../screens/landscape/nutrition_landscape_view.dart';
import '../../screens/nutrition_cards.dart';
import '../../screens/seasoning_card.dart';
import '../../screens/water_screen.dart';
import '../../services/cross_module_intelligence.dart';
import '../../services/meal_photo_library.dart';
import '../../theme/app_theme.dart';
import '../../theme/food_images.dart';
import 'nutrition_design_system.dart';
import 'nutrition_food_sheet.dart';

/// Tab "Hôm nay" của module Dinh dưỡng (Emerald Glassmorphism v2.4).
///
/// Bảo toàn toàn bộ nghiệp vụ từ `_TodayTab` cũ, bổ sung:
/// - Thanh chọn ngày kính mờ ghim đầu trang (portrait) hoặc gọn cột trái (landscape)
/// - Hero calo gradient ngọc lục bảo với vòng lớn + 3 vòng mini P/C/F
/// - Thẻ nước uống 3D có nút cộng nhanh +250 / +500 ml & hoàn tác
/// - Nhật ký 4 bữa dạng timeline thu/mở mượt mà, bố cục 2 dòng không tràn ở 360dp
class NutritionTodayTab extends StatelessWidget {
  const NutritionTodayTab({super.key, required this.nutrition});

  final NutritionRepository nutrition;

  @override
  Widget build(BuildContext context) {
    final summary = nutrition.summary;
    final user = AuthScope.of(context).currentUser;
    final healthGoal = user?.healthGoal ?? 'Giữ dáng';
    final targets = nutrition.macroTargets(healthGoal);
    final activeSlot = suggestedSlot(nutrition);
    final isLandscape =
        MediaQuery.orientationOf(context) == Orientation.landscape;

    final heroTitle = nutrition.isToday
        ? 'Tổng calo hôm nay'
        : nutrition.isFutureDay
            ? 'Calo dự kiến ${formatShortDay(nutrition.selectedDay)}'
            : 'Tổng calo ${formatShortDay(nutrition.selectedDay)}';

    final overview = <Widget>[
      NutritionStaggerItem(
        index: 0,
        child: NutritionCalorieHero(
          summary: summary,
          title: heroTitle,
          proteinTargetG: targets.proteinG.toDouble(),
          carbsTargetG: targets.carbsG.toDouble(),
          fatTargetG: targets.fatG.toDouble(),
        ),
      ),
      const SizedBox(height: 14),
      // Không vẽ giao diện: chỉ lắng nghe & chúc mừng khi vừa đạt mục tiêu.
      GoalCelebrationListener(nutrition: nutrition),
      NutritionStaggerItem(
        index: 1,
        child: MacroGoalsCard(nutrition: nutrition),
      ),
      NutritionStaggerItem(
        index: 2,
        child: _HydrationCard(nutrition: nutrition),
      ),
      const SizedBox(height: 14),
      NutritionStaggerItem(
        index: 3,
        child: QuickAddCard(nutrition: nutrition),
      ),
      const SizedBox(height: 14),
      NutritionStaggerItem(
        index: 4,
        child: SeasoningCard(nutrition: nutrition),
      ),
    ];

    final diary = <Widget>[
      if (!isLandscape) const SizedBox(height: 14),
      NutritionStaggerItem(
        index: 5,
        child: NutritionSectionHeader(
          title: 'Nhật ký bữa ăn',
          subtitle: nutrition.todayEntries.isEmpty
              ? 'Chạm + ở mỗi bữa để ghi món nhanh'
              : '${nutrition.todayEntries.length} món · ${summary.calories} kcal',
          actionLabel: 'Thêm món',
          actionIcon: Icons.add_rounded,
          onAction: () => chooseNutritionAddFood(context, nutrition),
        ),
      ),
      const SizedBox(height: 10),
      for (var i = 0; i < MealSlot.values.length; i++)
        NutritionStaggerItem(
          index: 6 + i,
          child: _CollapsibleMealCard(
            slot: MealSlot.values[i],
            calories: nutrition.mealCalories(MealSlot.values[i]),
            totalCalories: summary.calories,
            entries: nutrition.todayEntries
                .where((entry) => entry.slot == MealSlot.values[i])
                .toList(),
            nutrition: nutrition,
            initiallyExpanded: nutrition.todayEntries
                    .any((entry) => entry.slot == MealSlot.values[i]) ||
                MealSlot.values[i] == activeSlot,
            isFirst: i == 0,
            isLast: i == MealSlot.values.length - 1,
          ),
        ),
      const SizedBox(height: 6),
      NutritionStaggerItem(
        index: 10,
        child: NutrientBalanceCard(nutrition: nutrition),
      ),
      NutritionStaggerItem(
        index: 11,
        child: MealSuggestionCard(nutrition: nutrition),
      ),
    ];

    // Màn ngang: 2 cột cuộn độc lập với PageStorageKey('nutrition-overview') và
    // PageStorageKey('nutrition-diary') để giữ vị trí cuộn & đạt test layout.
    if (isLandscape) {
      return NutritionColumns(
        overview: [
          _DayNavigator(nutrition: nutrition, compact: true),
          const SizedBox(height: 8),
          ...overview,
        ],
        diary: diary,
      );
    }

    return NutritionScrollTopWrapper(
      builder: (scroll) => CustomScrollView(
        controller: scroll,
        slivers: [
          SliverPersistentHeader(
            pinned: true,
            delegate: _PinnedDayBarDelegate(
              child: _DayNavigator(nutrition: nutrition),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
            sliver: SliverList(
              delegate: SliverChildListDelegate([...overview, ...diary]),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// 1. Sticky Day Navigator (Glass pill)
// ---------------------------------------------------------------------------

class _PinnedDayBarDelegate extends SliverPersistentHeaderDelegate {
  const _PinnedDayBarDelegate({required this.child});

  final Widget child;

  static const double _height = 64;

  @override
  double get minExtent => _height;

  @override
  double get maxExtent => _height;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return Container(
      color: NutritionPalette.backgroundOf(context).withValues(
        alpha: overlapsContent ? 0.72 : 0.92,
      ),
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
      alignment: Alignment.center,
      child: child,
    );
  }

  @override
  bool shouldRebuild(covariant _PinnedDayBarDelegate oldDelegate) =>
      oldDelegate.child != child;
}

class _DayNavigator extends StatelessWidget {
  const _DayNavigator({
    required this.nutrition,
    this.compact = false,
  });

  final NutritionRepository nutrition;
  final bool compact;

  Future<void> _pick(BuildContext context) async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: nutrition.selectedDay,
      firstDate: DateTime(now.year - 2, 1, 1),
      lastDate: DateTime(now.year + 1, 12, 31),
      helpText: 'Chọn ngày xem',
      cancelText: 'Hủy',
      confirmText: 'Xem',
    );
    if (picked != null) await nutrition.selectDay(picked);
  }

  void _shift(int days) {
    HapticFeedback.selectionClick();
    final d = nutrition.selectedDay;
    nutrition.selectDay(DateTime(d.year, d.month, d.day + days));
  }

  @override
  Widget build(BuildContext context) {
    final day = nutrition.selectedDay;
    final statusLabel = nutrition.isToday
        ? 'Hôm nay'
        : nutrition.isFutureDay
            ? 'Kế hoạch'
            : 'Đã qua';

    final radius = BorderRadius.circular(compact ? 18 : 24);
    final pillContent = Container(
      height: compact ? 42 : 50,
      padding: const EdgeInsets.symmetric(horizontal: 4),
      decoration: BoxDecoration(
        color: NutritionPalette.backgroundOf(context).withValues(alpha: 0.82),
        borderRadius: radius,
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.9),
          width: 1.2,
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x120F241D),
            blurRadius: 14,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          _DayChevronButton(
            icon: Icons.chevron_left_rounded,
            tooltip: 'Ngày trước',
            compact: compact,
            onTap: () => _shift(-1),
          ),
          Expanded(
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () => _pick(context),
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: compact ? 4 : 6,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(
                        Icons.calendar_month_rounded,
                        size: 16,
                        color: AppTheme.primary,
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          formatNutritionDay(day),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: compact ? 12.5 : 13.5,
                            fontWeight: FontWeight.w800,
                            color: NutritionPalette.textPrimaryOf(context),
                            letterSpacing: -0.2,
                          ),
                        ),
                      ),
                      if (nutrition.isToday || compact) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: nutrition.isToday
                                ? NutritionPalette.emerald.withValues(alpha: 0.14)
                                : NutritionPalette.mintSurfaceOf(context),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            statusLabel,
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: nutrition.isToday
                                  ? NutritionPalette.emeraldDeep
                                  : NutritionPalette.textSecondaryOf(context),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
          if (!nutrition.isToday) ...[
            Material(
              color: AppTheme.primary.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(14),
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () {
                  HapticFeedback.selectionClick();
                  nutrition.selectDay(DateTime.now());
                },
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: compact ? 7 : 9,
                    vertical: compact ? 4 : 5,
                  ),
                  child: Text(
                    'Hôm nay',
                    style: TextStyle(
                      fontSize: compact ? 11 : 11.5,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.primary,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 2),
          ],
          _DayChevronButton(
            icon: Icons.chevron_right_rounded,
            tooltip: 'Ngày sau',
            compact: compact,
            onTap: () => _shift(1),
          ),
        ],
      ),
    );

    return ClipRRect(
      borderRadius: radius,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: pillContent,
      ),
    );
  }
}

class _DayChevronButton extends StatelessWidget {
  const _DayChevronButton({
    required this.icon,
    required this.tooltip,
    required this.compact,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final bool compact;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final size = compact ? 32.0 : 38.0;
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.transparent,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(
            width: size,
            height: size,
            child: Icon(
              icon,
              size: compact ? 20 : 22,
              color: NutritionPalette.textPrimaryOf(context),
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// 2. Calorie Hero Card (Emerald Gradient + large ring + 3 mini macro rings)
// ---------------------------------------------------------------------------

class NutritionCalorieHero extends StatelessWidget {
  const NutritionCalorieHero({
    super.key,
    required this.summary,
    this.title = 'Tổng calo hôm nay',
    required this.proteinTargetG,
    required this.carbsTargetG,
    required this.fatTargetG,
  });

  final NutritionSummary summary;
  final String title;
  final double proteinTargetG;
  final double carbsTargetG;
  final double fatTargetG;

  Color _ringStartColor(int percent) {
    if (percent > 100) return const Color(0xFFFCA5A5);
    if (percent >= 85) return const Color(0xFFFDE68A);
    return const Color(0xFFA7F3D0);
  }

  Color _ringEndColor(int percent) {
    if (percent > 100) return NutritionPalette.overLimit;
    if (percent >= 85) return NutritionPalette.warn;
    return Colors.white;
  }

  @override
  Widget build(BuildContext context) {
    final remaining = summary.remainingCalories;
    final over = remaining < 0;
    final percent = summary.rawPercent;
    final ringStart = _ringStartColor(percent);
    final ringEnd = _ringEndColor(percent);

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF10B981),
            Color(0xFF059669),
            Color(0xFF047857),
          ],
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF059669).withValues(alpha: 0.34),
            blurRadius: 24,
            offset: const Offset(0, 12),
          ),
          BoxShadow(
            color: NutritionPalette.emerald.withValues(alpha: 0.16),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(28),
        child: Stack(
          children: [
            // Texture ảnh nền tinh tế (opacity 0.14)
            Positioned.fill(
              child: Opacity(
                opacity: 0.14,
                child: Image.asset(
                  'assets/images/home/calorie_bg.jpg',
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => const SizedBox.shrink(),
                ),
              ),
            ),
            // Ánh sáng trang trí góc trên phải
            Positioned(
              top: -40,
              right: -30,
              child: IgnorePointer(
                child: Container(
                  width: 150,
                  height: 150,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white.withValues(alpha: 0.08),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Header row: info trái + vòng tròn lớn phải
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  width: 26,
                                  height: 26,
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.18),
                                    borderRadius: BorderRadius.circular(9),
                                  ),
                                  child: const Icon(
                                    Icons.local_fire_department_rounded,
                                    color: Color(0xFFFDE68A),
                                    size: 16,
                                  ),
                                ),
                                const SizedBox(width: 7),
                                Expanded(
                                  child: Text(
                                    title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: Colors.white.withValues(alpha: 0.92),
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  NutritionAnimatedInt(
                                    value: summary.calories,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 38,
                                      height: 1,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: -0.8,
                                    ),
                                  ),
                                  const Padding(
                                    padding: EdgeInsets.only(left: 5, bottom: 4),
                                    child: Text(
                                      'kcal',
                                      style: TextStyle(
                                        color: Colors.white70,
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 5),
                            Text(
                              'Mục tiêu ${summary.calorieGoal} kcal',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.8),
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            const SizedBox(height: 11),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: over
                                    ? NutritionPalette.overLimit
                                        .withValues(alpha: 0.34)
                                    : Colors.white.withValues(alpha: 0.2),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.24),
                                ),
                              ),
                              child: Text(
                                over
                                    ? 'Vượt ${-remaining} kcal'
                                    : 'Còn $remaining kcal',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      NutritionCircularRing(
                        progress: summary.calorieProgress,
                        size: 122,
                        strokeWidth: 11,
                        color: ringStart,
                        endColor: ringEnd,
                        trackColor: Colors.white.withValues(alpha: 0.2),
                        center: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            NutritionAnimatedInt(
                              value: percent,
                              suffix: '%',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 22,
                                height: 1.05,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              over ? 'vượt mức' : 'hoàn thành',
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.8),
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  // 3 mini circular rings cho Protein / Carb / Fat
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.18),
                      ),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: _HeroMiniMacroRing(
                            label: 'Protein',
                            grams: summary.protein,
                            targetG: proteinTargetG,
                            color: const Color(0xFFA7F3D0),
                            endColor: NutritionPalette.protein,
                          ),
                        ),
                        Container(
                          width: 1,
                          height: 46,
                          color: Colors.white.withValues(alpha: 0.16),
                        ),
                        Expanded(
                          child: _HeroMiniMacroRing(
                            label: 'Carb',
                            grams: summary.carbs,
                            targetG: carbsTargetG,
                            color: const Color(0xFF7DD3FC),
                            endColor: NutritionPalette.carb,
                          ),
                        ),
                        Container(
                          width: 1,
                          height: 46,
                          color: Colors.white.withValues(alpha: 0.16),
                        ),
                        Expanded(
                          child: _HeroMiniMacroRing(
                            label: 'Fat',
                            grams: summary.fat,
                            targetG: fatTargetG,
                            color: const Color(0xFFFDE68A),
                            endColor: NutritionPalette.fat,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HeroMiniMacroRing extends StatelessWidget {
  const _HeroMiniMacroRing({
    required this.label,
    required this.grams,
    required this.targetG,
    required this.color,
    required this.endColor,
  });

  final String label;
  final double grams;
  final double targetG;
  final Color color;
  final Color endColor;

  @override
  Widget build(BuildContext context) {
    final ratio = targetG > 0 ? grams / targetG : 0.0;
    final pct = (ratio * 100).round();

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          NutritionCircularRing(
            progress: ratio,
            size: 44,
            strokeWidth: 4.5,
            color: color,
            endColor: endColor,
            trackColor: Colors.white.withValues(alpha: 0.2),
            center: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                '$pct%',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.85),
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 1),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              '${grams.round()}/${targetG.round()}g',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// 3. Hydration Tracker Card (3D animated liquid drop + quick add buttons)
// ---------------------------------------------------------------------------

class _HydrationCard extends StatelessWidget {
  const _HydrationCard({required this.nutrition});

  final NutritionRepository nutrition;

  Future<void> _openWaterScreen(BuildContext context) {
    return Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const WaterScreen()),
    );
  }

  Future<void> _addWater(BuildContext context, int deltaMl) async {
    final userId = AuthScope.of(context, listen: false).currentUser?.id;
    if (userId == null) {
      await _openWaterScreen(context);
      return;
    }
    HapticFeedback.selectionClick();
    await nutrition.addWater(userId: userId, deltaMl: deltaMl);
  }

  Future<void> _undo(BuildContext context) async {
    final userId = AuthScope.of(context, listen: false).currentUser?.id;
    if (userId == null) return;
    HapticFeedback.selectionClick();
    await nutrition.undoWater(userId: userId);
  }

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
    final rawPercent = goal > 0 ? ((ml / goal) * 100).round() : 0;
    final done = ml >= goal;

    return NutritionGlassCard(
      padding: EdgeInsets.zero,
      radius: 24,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => _openWaterScreen(context),
          borderRadius: BorderRadius.circular(24),
          splashColor: NutritionPalette.hydration.withValues(alpha: 0.1),
          child: Padding(
            padding: const EdgeInsets.all(15),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    NutritionLiquidDrop(
                      progress: progress,
                      size: 76,
                      center: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: progress >= 0.45
                              ? Colors.black.withValues(alpha: 0.18)
                              : Colors.white.withValues(alpha: 0.72),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          '$rawPercent%',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                            color: progress >= 0.45
                                ? Colors.white
                                : NutritionPalette.hydrationDeep,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(
                                Icons.water_drop_rounded,
                                size: 17,
                                color: NutritionPalette.hydration,
                              ),
                              const SizedBox(width: 5),
                              Expanded(
                                child: Text(
                                  'Nước uống',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w800,
                                    color: NutritionPalette.textPrimaryOf(context),
                                  ),
                                ),
                              ),
                              Icon(
                                Icons.chevron_right_rounded,
                                size: 20,
                                color: NutritionPalette.textSecondaryOf(context),
                              ),
                            ],
                          ),
                          const SizedBox(height: 5),
                          Wrap(
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: 6,
                            runSpacing: 4,
                            children: [
                              Text(
                                '${formatLiters(ml)} / ${formatLiters(goal)} L',
                                style: const TextStyle(
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.w800,
                                  color: NutritionPalette.hydrationDeep,
                                ),
                              ),
                              if (done)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 7,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: NutritionPalette.proteinTint,
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: const Text(
                                    'Đạt mục tiêu',
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w700,
                                      color: NutritionPalette.emeraldDeep,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          if (extraWorkoutMl > 0) ...[
                            const SizedBox(height: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: NutritionPalette.hydrationTint,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: NutritionPalette.hydration
                                      .withValues(alpha: 0.25),
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.fitness_center_rounded,
                                    size: 12,
                                    color: NutritionPalette.hydrationDeep,
                                  ),
                                  const SizedBox(width: 4),
                                  Flexible(
                                    child: Text(
                                      'Nền ${formatLiters(baseGoal)} L + bù tập +$extraWorkoutMl ml',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w700,
                                        color: NutritionPalette.hydrationDeep,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ] else ...[
                            const SizedBox(height: 3),
                            Text(
                              done
                                  ? 'Tuyệt vời! Bạn đã uống đủ nước hôm nay.'
                                  : 'Còn thiếu ${formatLiters((goal - ml).clamp(0, goal))} L để đạt mục tiêu',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11.5,
                                color: NutritionPalette.textSecondaryOf(context),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _QuickWaterButton(
                      label: '+250 ml',
                      icon: Icons.local_drink_rounded,
                      filled: true,
                      onTap: () => _addWater(context, 250),
                    ),
                    _QuickWaterButton(
                      label: '+500 ml',
                      icon: Icons.water_drop_rounded,
                      filled: false,
                      onTap: () => _addWater(context, 500),
                    ),
                    if (nutrition.canUndoWater)
                      _QuickWaterButton(
                        label: 'Hoàn tác',
                        icon: Icons.undo_rounded,
                        filled: false,
                        muted: true,
                        onTap: () => _undo(context),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _QuickWaterButton extends StatelessWidget {
  const _QuickWaterButton({
    required this.label,
    required this.icon,
    required this.onTap,
    this.filled = false,
    this.muted = false,
  });

  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final bool filled;
  final bool muted;

  @override
  Widget build(BuildContext context) {
    final bg = filled
        ? NutritionPalette.hydration
        : muted
            ? NutritionPalette.mintSurfaceOf(context)
            : NutritionPalette.hydrationTint;
    final fg = filled
        ? Colors.white
        : muted
            ? NutritionPalette.textSecondaryOf(context)
            : NutritionPalette.hydrationDeep;
    final border = filled
        ? Colors.transparent
        : muted
            ? NutritionPalette.cardBorderOf(context)
            : NutritionPalette.hydration.withValues(alpha: 0.25);

    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: border),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 15, color: fg),
              const SizedBox(width: 5),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: fg,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// 4. Meal Diary: Collapsible Timeline Meal Cards
// ---------------------------------------------------------------------------

class _CollapsibleMealCard extends StatefulWidget {
  const _CollapsibleMealCard({
    required this.slot,
    required this.calories,
    required this.totalCalories,
    required this.entries,
    required this.nutrition,
    required this.initiallyExpanded,
    required this.isFirst,
    required this.isLast,
  });

  final MealSlot slot;
  final int calories;
  final int totalCalories;
  final List<MealEntry> entries;
  final NutritionRepository nutrition;
  final bool initiallyExpanded;
  final bool isFirst;
  final bool isLast;

  @override
  State<_CollapsibleMealCard> createState() => _CollapsibleMealCardState();
}

class _CollapsibleMealCardState extends State<_CollapsibleMealCard> {
  late bool _expanded = widget.initiallyExpanded;

  @override
  void didUpdateWidget(covariant _CollapsibleMealCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Tự mở thẻ khi bữa vừa có món mới được thêm vào.
    if (oldWidget.entries.isEmpty && widget.entries.isNotEmpty && !_expanded) {
      _expanded = true;
    }
  }

  Future<void> _saveAsCombo(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final name = await showDialog<String>(
      context: context,
      builder: (_) => _NameDialog(initial: widget.slot.label),
    );
    if (name == null || widget.entries.isEmpty) return;
    await widget.nutrition.saveCombo(
      userId: widget.entries.first.userId,
      name: name,
      items: [
        for (final e in widget.entries)
          PortionedFood(widget.nutrition.foodFromEntry(e), e.portion),
      ],
    );
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          content: Text(
            'Đã lưu combo "${name.isEmpty ? 'Combo của tôi' : name}".',
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final slot = widget.slot;
    final entries = widget.entries;
    final color = nutritionSlotColor(slot);
    final tint = nutritionSlotTint(slot);
    final sharePct = widget.totalCalories > 0
        ? ((widget.calories / widget.totalCalories) * 100).round()
        : 0;
    final disableAnim = MediaQuery.disableAnimationsOf(context);

    // Món chính trước, gia vị nêm thêm xếp sau.
    final sorted = [
      ...entries.where((e) => !isSeasoningMealEntry(widget.nutrition, e)),
      ...entries.where((e) => isSeasoningMealEntry(widget.nutrition, e)),
    ];

    final sumP = entries.fold<double>(0, (s, e) => s + e.protein);
    final sumC = entries.fold<double>(0, (s, e) => s + e.carbs);
    final sumF = entries.fold<double>(0, (s, e) => s + e.fat);

    final subtitle = entries.isEmpty
        ? 'Chưa ghi món nào'
        : '${entries.length} món · ${widget.calories} kcal · $sharePct% ngày';

    return Stack(
      children: [
        // Đường nối timeline dọc phía sau node (không dùng IntrinsicHeight)
        Positioned(
          left: 7,
          top: widget.isFirst ? 33 : 0,
          bottom: widget.isLast ? null : 0,
          height: widget.isLast ? (widget.isFirst ? 0 : 33) : null,
          child: Container(
            width: 2,
            color: NutritionPalette.cardBorderOf(context),
          ),
        ),
        // Node tròn căn theo ảnh thumbnail đầu thẻ
        Positioned(
          left: 3,
          top: 28,
          child: Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(
              color: entries.isNotEmpty ? color : Colors.white,
              shape: BoxShape.circle,
              border: Border.all(color: color, width: 2),
            ),
          ),
        ),
        // Thẻ bữa ăn chính
        Padding(
          padding: const EdgeInsets.only(left: 22, bottom: 12),
          child: NutritionWhiteCard(
            padding: EdgeInsets.zero,
            radius: 22,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                    // Header (chạm để thu/mở)
                    Material(
                      color: Colors.transparent,
                      child: InkWell(
                        borderRadius: BorderRadius.vertical(
                          top: const Radius.circular(22),
                          bottom: Radius.circular(_expanded ? 0 : 22),
                        ),
                        onTap: () {
                          HapticFeedback.selectionClick();
                          setState(() => _expanded = !_expanded);
                        },
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(12, 12, 10, 12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  // Thumbnail 48x48
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(14),
                                    child: SizedBox(
                                      width: 48,
                                      height: 48,
                                      child: Image.asset(
                                        nutritionSlotAsset(slot),
                                        fit: BoxFit.cover,
                                        cacheWidth: 160,
                                        errorBuilder: (_, _, _) => Container(
                                          color: tint,
                                          alignment: Alignment.center,
                                          child: Icon(
                                            nutritionSlotIcon(slot),
                                            color: color,
                                            size: 24,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  // Tiêu đề + thống kê calo/% ngày
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Flexible(
                                              child: Text(
                                                slot.label,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(
                                                  fontSize: 15,
                                                  fontWeight: FontWeight.w800,
                                                  color: NutritionPalette
                                                      .textPrimary,
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 2),
                                            AnimatedRotation(
                                              turns: _expanded ? 0.5 : 0.0,
                                              duration: disableAnim
                                                  ? Duration.zero
                                                  : const Duration(
                                                      milliseconds: 220,
                                                    ),
                                              child: const Icon(
                                                Icons.keyboard_arrow_down_rounded,
                                                size: 18,
                                                color: NutritionPalette
                                                    .textSecondary,
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          subtitle,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 11.5,
                                            fontWeight: entries.isNotEmpty
                                                ? FontWeight.w600
                                                : FontWeight.w500,
                                            color: entries.isNotEmpty
                                                ? color
                                                : NutritionPalette
                                                    .textSecondary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  if (entries.length >= 2) ...[
                                    const SizedBox(width: 4),
                                    Tooltip(
                                      message: 'Lưu thành combo',
                                      child: Material(
                                        color: tint,
                                        shape: const CircleBorder(),
                                        child: InkWell(
                                          customBorder: const CircleBorder(),
                                          onTap: () => _saveAsCombo(context),
                                          child: SizedBox(
                                            width: 32,
                                            height: 32,
                                            child: Icon(
                                              Icons.bookmark_add_outlined,
                                              size: 17,
                                              color: color,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                  const SizedBox(width: 6),
                                  Tooltip(
                                    message:
                                        'Thêm món vào ${slot.label.toLowerCase()}',
                                    child: Material(
                                      color: NutritionPalette.emerald,
                                      shape: const CircleBorder(),
                                      child: InkWell(
                                        customBorder: const CircleBorder(),
                                        onTap: () => chooseNutritionAddFood(
                                          context,
                                          widget.nutrition,
                                          defaultSlot: slot,
                                        ),
                                        child: const SizedBox(
                                          width: 34,
                                          height: 34,
                                          child: Icon(
                                            Icons.add_rounded,
                                            size: 20,
                                            color: Colors.white,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              if (entries.isNotEmpty) ...[
                                const SizedBox(height: 9),
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 4,
                                  children: [
                                    NutritionMacroChip(
                                      label: 'P',
                                      value: '${sumP.round()}g',
                                      color: NutritionPalette.protein,
                                    ),
                                    NutritionMacroChip(
                                      label: 'C',
                                      value: '${sumC.round()}g',
                                      color: NutritionPalette.carb,
                                    ),
                                    NutritionMacroChip(
                                      label: 'F',
                                      value: '${sumF.round()}g',
                                      color: NutritionPalette.fat,
                                    ),
                                  ],
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                    // Nội dung thu/mở mượt mà
                    AnimatedCrossFade(
                      duration: disableAnim
                          ? Duration.zero
                          : const Duration(milliseconds: 240),
                      sizeCurve: Curves.easeOutCubic,
                      crossFadeState: _expanded
                          ? CrossFadeState.showSecond
                          : CrossFadeState.showFirst,
                      firstChild: const SizedBox(width: double.infinity),
                      secondChild: Padding(
                        padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                        child: Column(
                          children: [
                            Divider(
                              height: 1,
                              color: NutritionPalette.dividerOf(context),
                            ),
                            if (entries.isEmpty) ...[
                              const SizedBox(height: 8),
                              _EmptyMealHint(
                                slot: slot,
                                onAdd: () => chooseNutritionAddFood(
                                  context,
                                  widget.nutrition,
                                  defaultSlot: slot,
                                ),
                              ),
                            ] else ...[
                              const SizedBox(height: 6),
                              for (var i = 0; i < sorted.length; i++) ...[
                                _SwipeEntryRow(
                                  entry: sorted[i],
                                  color: color,
                                  nutrition: widget.nutrition,
                                ),
                                if (i < sorted.length - 1)
                                  Divider(
                                    height: 1,
                                    color: NutritionPalette.dividerOf(context),
                                  ),
                              ],
                            ],
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      );
  }
}

class _SwipeEntryRow extends StatelessWidget {
  const _SwipeEntryRow({
    required this.entry,
    required this.color,
    required this.nutrition,
  });

  final MealEntry entry;
  final Color color;
  final NutritionRepository nutrition;

  void _remove(BuildContext context) {
    final messenger = ScaffoldMessenger.of(context);
    final goal = nutrition.summary.calorieGoal;
    final removed = entry;
    // Cập nhật UI ngay, giữ future để "Hoàn tác" luôn chạy SAU khi xóa xong.
    final removal = nutrition.removeEntry(
      userId: removed.userId,
      entryId: removed.id,
      calorieGoal: goal,
    );
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          persist: false,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          content: Text('Đã xóa ${removed.foodName}.'),
          duration: const Duration(seconds: 5),
          action: SnackBarAction(
            label: 'Hoàn tác',
            onPressed: () async {
              HapticFeedback.selectionClick();
              await removal;
              await nutrition.restoreEntry(entry: removed, calorieGoal: goal);
            },
          ),
        ),
      );
  }

  Future<void> _edit(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _EditEntrySheet(entry: entry, nutrition: nutrition),
    );
  }

  void _openFridge(BuildContext context) {
    final tags = pantrySuggestions(nutrition.foodFromEntry(entry));
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => MealPlannerWizardScreen(
          initialStep: 6,
          initialProfile: nutrition.mealPlannerProfile,
          suggestedPantry: tags,
          sourceDish: entry.foodName,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isSeasoning = isSeasoningMealEntry(nutrition, entry);
    final hasExtra = entry.hasNote || entry.photoPath != null;

    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: Dismissible(
        key: ValueKey(entry.id),
        direction: DismissDirection.endToStart,
        onDismissed: (_) => _remove(context),
        background: Container(
          alignment: Alignment.centerRight,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          color: NutritionPalette.overLimit,
          child: const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Xóa',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
              SizedBox(width: 6),
              Icon(
                Icons.delete_outline_rounded,
                color: Colors.white,
                size: 18,
              ),
            ],
          ),
        ),
        child: Material(
          color: Colors.white,
          child: InkWell(
            onTap: () => _edit(context),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 2),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Dòng 1: Thumbnail + Tên & khẩu phần + Calo đậm
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      if (entry.photoPath != null)
                        GestureDetector(
                          onTap: () => showMealPhoto(context, entry.photoPath!),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: Image.file(
                              File(entry.photoPath!),
                              width: 44,
                              height: 44,
                              fit: BoxFit.cover,
                              cacheWidth: 160,
                              errorBuilder: (_, _, _) => Container(
                                width: 44,
                                height: 44,
                                color: NutritionPalette.mintSurfaceOf(context),
                                alignment: Alignment.center,
                                child: Icon(
                                  Icons.broken_image_outlined,
                                  size: 18,
                                  color: NutritionPalette.textSecondaryOf(context),
                                ),
                              ),
                            ),
                          ),
                        )
                      else
                        Builder(
                          builder: (_) {
                            final food = nutrition.foodFromEntry(entry);
                            return FoodThumb(
                              food: food,
                              size: 44,
                              radius: 12,
                              background: nutritionFoodTint(food),
                              fallback: Icon(
                                nutritionFoodIcon(food),
                                color: nutritionFoodColor(food),
                                size: 22,
                              ),
                            );
                          },
                        ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              isSeasoning
                                  ? 'Nêm thêm: ${entry.foodName}'
                                  : entry.foodName,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                color: NutritionPalette.textPrimaryOf(context),
                                height: 1.2,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              entry.portionLabel,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11.5,
                                color: NutritionPalette.textSecondaryOf(context),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            '${entry.calories}',
                            style: TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w800,
                              color: NutritionPalette.textPrimaryOf(context),
                              height: 1.1,
                            ),
                          ),
                          Text(
                            'kcal',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              color: NutritionPalette.textSecondaryOf(context),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  // Dòng 2: 3 chip macro P/C/F + các nút thao tác (Sửa, Ghi chú/Ảnh, Xóa)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        child: Wrap(
                          spacing: 4,
                          runSpacing: 4,
                          children: [
                            _CompactMacroPill(
                              label: 'P',
                              value: '${entry.protein.round()}g',
                              color: NutritionPalette.protein,
                            ),
                            _CompactMacroPill(
                              label: 'C',
                              value: '${entry.carbs.round()}g',
                              color: NutritionPalette.carb,
                            ),
                            _CompactMacroPill(
                              label: 'F',
                              value: '${entry.fat.round()}g',
                              color: NutritionPalette.fat,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 4),
                      _EntryActionButton(
                        icon: Icons.edit_outlined,
                        color: NutritionPalette.textSecondaryOf(context),
                        tooltip: 'Sửa món',
                        onTap: () => _edit(context),
                      ),
                      _EntryActionButton(
                        icon: hasExtra
                            ? Icons.sticky_note_2_rounded
                            : Icons.sticky_note_2_outlined,
                        color: hasExtra
                            ? AppTheme.primary
                            : NutritionPalette.textSecondaryOf(context),
                        tooltip: 'Ghi chú & ảnh',
                        onTap: () =>
                            showEntryNoteSheet(context, nutrition, entry),
                      ),
                      _EntryActionButton(
                        icon: Icons.delete_outline_rounded,
                        color: NutritionPalette.overLimit,
                        tooltip: 'Xóa món',
                        onTap: () => _remove(context),
                      ),
                    ],
                  ),
                  // Ghi chú & nút Tủ lạnh khi có note hoặc ảnh
                  if (hasExtra) ...[
                    const SizedBox(height: 6),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: NutritionPalette.mintSurfaceOf(context),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          if (entry.hasNote)
                            ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 220),
                              child: Text(
                                entry.note!,
                                maxLines: 3,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontStyle: FontStyle.italic,
                                  color: NutritionPalette.textSecondaryOf(context),
                                ),
                              ),
                            ),
                          Material(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(10),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(10),
                              onTap: () => _openFridge(context),
                              child: const Padding(
                                padding: EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 5,
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.kitchen_outlined,
                                      size: 14,
                                      color: NutritionPalette.emeraldDeep,
                                    ),
                                    SizedBox(width: 4),
                                    Text(
                                      'Tủ lạnh',
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w700,
                                        color: NutritionPalette.emeraldDeep,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CompactMacroPill extends StatelessWidget {
  const _CompactMacroPill({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        '$label $value',
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
          color: color == NutritionPalette.fat
              ? const Color(0xFFB45309)
              : color == NutritionPalette.carb
                  ? NutritionPalette.hydrationDeep
                  : NutritionPalette.emeraldDeep,
        ),
      ),
    );
  }
}

class _EntryActionButton extends StatelessWidget {
  const _EntryActionButton({
    required this.icon,
    required this.color,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final Color color;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkResponse(
        onTap: onTap,
        radius: 17,
        child: SizedBox(
          width: 30,
          height: 30,
          child: Icon(icon, size: 17, color: color),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// 5. Empty Meal Hint, Edit Entry Sheet & Save Combo Name Dialog
// ---------------------------------------------------------------------------

class _EmptyMealHint extends StatelessWidget {
  const _EmptyMealHint({
    required this.slot,
    required this.onAdd,
  });

  final MealSlot slot;
  final VoidCallback onAdd;

  String get _message {
    switch (slot) {
      case MealSlot.breakfast:
        return 'Bụng đang réo kìa! Bạn ăn sáng chưa?';
      case MealSlot.lunch:
        return 'Trưa rồi mà bụng vẫn trống. Ăn gì chưa nè?';
      case MealSlot.dinner:
        return 'Bữa tối đang chờ bạn đó. Ăn gì chưa nè?';
      case MealSlot.snack:
        return 'Thèm chút gì nhẹ nhàng không nào?';
    }
  }

  @override
  Widget build(BuildContext context) {
    final color = nutritionSlotColor(slot);
    final tint = nutritionSlotTint(slot);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: tint,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(nutritionSlotIcon(slot), color: color, size: 20),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              _message,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: NutritionPalette.textSecondaryOf(context),
              ),
            ),
          ),
          const SizedBox(width: 8),
          TextButton(
            onPressed: onAdd,
            style: TextButton.styleFrom(
              foregroundColor: NutritionPalette.emeraldDeep,
              backgroundColor: NutritionPalette.mintSurfaceOf(context),
              visualDensity: VisualDensity.compact,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              textStyle: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
            child: const Text('Thêm'),
          ),
        ],
      ),
    );
  }
}

/// Sheet sửa một dòng nhật ký: đổi sang món khác và/hoặc đổi khẩu phần.
class _EditEntrySheet extends StatefulWidget {
  const _EditEntrySheet({required this.entry, required this.nutrition});

  final MealEntry entry;
  final NutritionRepository nutrition;

  @override
  State<_EditEntrySheet> createState() => _EditEntrySheetState();
}

class _EditEntrySheetState extends State<_EditEntrySheet> {
  final _controller = TextEditingController();
  late double _portion = widget.entry.portion;
  FoodItem? _picked;
  bool _saving = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  List<FoodItem> get _results {
    final q = _controller.text.trim();
    if (q.isEmpty && widget.nutrition.frequentFoods.isNotEmpty) {
      return widget.nutrition.frequentFoods;
    }
    return widget.nutrition.search(keyword: q).take(40).toList();
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    final n = widget.nutrition;
    await n.replaceEntryFood(
      entry: widget.entry,
      food: _picked ?? n.foodFromEntry(widget.entry),
      portion: _portion,
      calorieGoal: n.summary.calorieGoal,
    );
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final results = _results;
    final changed = _picked != null || _portion != widget.entry.portion;

    return Container(
      constraints: BoxConstraints(maxHeight: media.size.height * 0.85),
      padding: EdgeInsets.fromLTRB(20, 12, 20, 16 + media.viewInsets.bottom),
      decoration: BoxDecoration(
        color: NutritionPalette.backgroundOf(context),
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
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
                  color: Colors.black12,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'Sửa món · ${widget.entry.slot.label}',
              style: TextStyle(
                fontSize: 16.5,
                fontWeight: FontWeight.w800,
                color: NutritionPalette.textPrimaryOf(context),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              _picked == null
                  ? 'Đang là: ${widget.entry.foodName}'
                  : 'Đổi thành: ${_picked!.name} · ${_picked!.calories} kcal/phần',
              style: TextStyle(
                fontSize: 12.5,
                color: _picked == null
                    ? NutritionPalette.textSecondaryOf(context)
                    : NutritionPalette.emeraldDeep,
                fontWeight:
                    _picked == null ? FontWeight.normal : FontWeight.w700,
              ),
            ),
            const SizedBox(height: 10),
            NutritionWhiteCard(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              radius: 16,
              child: Row(
                children: [
                  Text(
                    'Khẩu phần',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: NutritionPalette.textPrimaryOf(context),
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    onPressed: _portion > 0.5
                        ? () => setState(() => _portion -= 0.5)
                        : null,
                    icon: const Icon(Icons.remove_circle_outline_rounded),
                    color: NutritionPalette.emeraldDeep,
                  ),
                  SizedBox(
                    width: 68,
                    child: Text(
                      formatPortionText(_portion),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: NutritionPalette.textPrimaryOf(context),
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => setState(() => _portion += 0.5),
                    icon: const Icon(Icons.add_circle_outline_rounded),
                    color: NutritionPalette.emeraldDeep,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _controller,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                hintText: 'Tìm món khác để thay thế...',
                prefixIcon: const Icon(
                  Icons.search_rounded,
                  color: NutritionPalette.emeraldDeep,
                ),
                filled: true,
                fillColor: NutritionPalette.surfaceOf(context),
                contentPadding: const EdgeInsets.symmetric(vertical: 10),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(
                    color: NutritionPalette.cardBorderOf(context),
                  ),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(
                    color: NutritionPalette.cardBorderOf(context),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Flexible(
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: results.length,
                itemBuilder: (_, i) {
                  final food = results[i];
                  final selected = _picked?.id == food.id;
                  return ListTile(
                    dense: true,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                    selected: selected,
                    selectedTileColor: NutritionPalette.mintSurfaceOf(context),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    leading: FoodThumb(
                      food: food,
                      size: 36,
                      radius: 10,
                      background: nutritionFoodTint(food),
                      fallback: Icon(
                        nutritionFoodIcon(food),
                        color: nutritionFoodColor(food),
                        size: 18,
                      ),
                    ),
                    title: Text(
                      food.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: NutritionPalette.textPrimaryOf(context),
                      ),
                    ),
                    subtitle: Text(
                      '${food.calories} kcal · ${food.servingLabel}',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: NutritionPalette.textSecondaryOf(context),
                      ),
                    ),
                    trailing: selected
                        ? const Icon(
                            Icons.check_circle_rounded,
                            color: NutritionPalette.emerald,
                          )
                        : null,
                    onTap: () => setState(() => _picked = food),
                  );
                },
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              height: 46,
              child: FilledButton(
                onPressed: (!changed || _saving) ? null : _save,
                style: FilledButton.styleFrom(
                  backgroundColor: NutritionPalette.emeraldDeep,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: const Text(
                  'Lưu thay đổi',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Hộp thoại đặt tên combo.
class _NameDialog extends StatefulWidget {
  const _NameDialog({required this.initial});

  final String initial;

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  late final _controller = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: NutritionPalette.surfaceOf(context),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      title: Text(
        'Lưu thành combo',
        style: TextStyle(
          fontWeight: FontWeight.w800,
          color: NutritionPalette.textPrimaryOf(context),
        ),
      ),
      content: TextField(
        controller: _controller,
        autofocus: true,
        maxLength: 30,
        textCapitalization: TextCapitalization.sentences,
        decoration: const InputDecoration(
          hintText: 'Ví dụ: Bữa sáng quen thuộc',
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Hủy'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_controller.text.trim()),
          style: FilledButton.styleFrom(
            backgroundColor: NutritionPalette.emeraldDeep,
          ),
          child: const Text('Lưu'),
        ),
      ],
    );
  }
}
