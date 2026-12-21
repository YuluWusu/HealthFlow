import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/app_scope.dart';
import '../data/auth_scope.dart';
import '../models/user.dart';
import '../services/adaptive_goal_engine.dart';
import '../services/audio_service.dart';
import '../theme/app_theme.dart';

/// Bảng chọn nhanh mục tiêu sức khỏe & mức độ vận động, hiển thị xem trước
/// tức thì sự thay đổi liên thông ở cả 3 mục (Dinh dưỡng · Nước · Tập luyện).
Future<void> showQuickGoalSwitcherSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => const _QuickGoalSwitcherSheet(),
  );
}

class _QuickGoalSwitcherSheet extends StatefulWidget {
  const _QuickGoalSwitcherSheet();

  @override
  State<_QuickGoalSwitcherSheet> createState() =>
      _QuickGoalSwitcherSheetState();
}

class _QuickGoalSwitcherSheetState extends State<_QuickGoalSwitcherSheet> {
  late String _goal;
  late String _activityLevel;
  late double _weightKg;
  bool _initialized = false;
  bool _saving = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    _initialized = true;
    final user = AuthScope.of(context, listen: false).currentUser;
    _goal = AdaptiveGoalEngine.supportedGoals.contains(user?.healthGoal)
        ? user!.healthGoal
        : 'Giữ dáng';
    _activityLevel = user?.activityLevel ?? 'light';
    _weightKg = (user?.weightKg ?? 60).clamp(30.0, 200.0);
  }

  Future<void> _apply(User user) async {
    if (_saving) return;
    setState(() => _saving = true);
    HapticFeedback.mediumImpact();
    AudioService().playSuccess();

    final auth = AuthScope.of(context, listen: false);
    final app = AppScope.of(context, listen: false);
    final plan = AdaptiveGoalEngine.compute(
      user,
      overrideGoal: _goal,
      overrideActivityLevel: _activityLevel,
      overrideWeightKg: _weightKg,
    );

    try {
      await auth.updateProfile(
        healthGoal: _goal,
        activityLevel: _activityLevel,
        weightKg: _weightKg,
        dailyCalorieGoal: plan.recommendedCalorieGoal,
        recordWeightMetric: (_weightKg - user.weightKg).abs() >= 0.1,
      );
      final updated = auth.currentUser;
      if (updated != null) {
        await app.nutrition.syncWithUserProfile(
          updated,
          dietModeOverride: plan.dietMode,
        );
      }
      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.floating,
            content: Text(
              'Đã cập nhật mục tiêu "$_goal": ${plan.recommendedCalorieGoal} kcal · ${plan.recommendedWorkoutMinutesPerDay} phút tập/ngày.',
            ),
          ),
        );
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text('Không thể cập nhật: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = AuthScope.of(context).currentUser;
    if (user == null) return const SizedBox.shrink();

    final plan = AdaptiveGoalEngine.compute(
      user,
      overrideGoal: _goal,
      overrideActivityLevel: _activityLevel,
      overrideWeightKg: _weightKg,
    );
    final surface = AppTheme.surfaceOf(context);
    final elevated = AppTheme.elevatedSurfaceOf(context);
    final textPrimary = AppTheme.textPrimaryOf(context);
    final textSecondary = AppTheme.textSecondaryOf(context);
    final border = AppTheme.borderColorOf(context);

    return Container(
      decoration: BoxDecoration(
        color: surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            20,
            12,
            20,
            20 + MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: border,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Đổi mục tiêu & thể trạng',
                style: TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                  color: textPrimary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Mọi chỉ tiêu ăn uống, nước và tập luyện tự động cập nhật theo bạn.',
                style: TextStyle(fontSize: 12.5, color: textSecondary),
              ),
              const SizedBox(height: 16),
              Text(
                'Bạn đang muốn gì?',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final g in AdaptiveGoalEngine.supportedGoals)
                    ChoiceChip(
                      label: Text(g),
                      selected: _goal == g,
                      onSelected: (_) {
                        HapticFeedback.selectionClick();
                        AudioService().playSwitch();
                        setState(() => _goal = g);
                      },
                      selectedColor: AppTheme.primary,
                      backgroundColor: elevated,
                      labelStyle: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                        color: _goal == g ? Colors.white : textPrimary,
                      ),
                      side: BorderSide(
                        color: _goal == g ? AppTheme.primary : border,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Cân nặng hiện tại',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: textPrimary,
                      ),
                    ),
                  ),
                  IconButton.filledTonal(
                    visualDensity: VisualDensity.compact,
                    onPressed: () {
                      HapticFeedback.selectionClick();
                      setState(() {
                        _weightKg = (_weightKg - 0.5).clamp(30.0, 200.0);
                      });
                    },
                    icon: const Icon(Icons.remove_rounded, size: 18),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    child: Text(
                      '${_weightKg.toStringAsFixed(1)} kg',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: textPrimary,
                      ),
                    ),
                  ),
                  IconButton.filledTonal(
                    visualDensity: VisualDensity.compact,
                    onPressed: () {
                      HapticFeedback.selectionClick();
                      setState(() {
                        _weightKg = (_weightKg + 0.5).clamp(30.0, 200.0);
                      });
                    },
                    icon: const Icon(Icons.add_rounded, size: 18),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                'Nhịp sinh hoạt hằng tuần',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final level in ActivityLevel.values)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(level.label),
                          selected: _activityLevel == level.storeName,
                          onSelected: (_) {
                            HapticFeedback.selectionClick();
                            AudioService().playSwitch();
                            setState(() => _activityLevel = level.storeName);
                          },
                          selectedColor: AppTheme.blue,
                          backgroundColor: elevated,
                          labelStyle: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: _activityLevel == level.storeName
                                ? Colors.white
                                : textPrimary,
                          ),
                          side: BorderSide(
                            color: _activityLevel == level.storeName
                                ? AppTheme.blue
                                : border,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppTheme.tintOf(
                    context,
                    AppTheme.lightGreen,
                    AppTheme.primary,
                  ),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: AppTheme.primary.withValues(alpha: 0.25),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: _PreviewStat(
                            label: 'Nạp/ngày',
                            value: '${plan.recommendedCalorieGoal} kcal',
                            sub: 'BMI ${plan.bmi.toStringAsFixed(1)} · ${plan.bmiLabel}',
                            color: AppTheme.primary,
                          ),
                        ),
                        Expanded(
                          child: _PreviewStat(
                            label: 'Đạm · Bột · Béo',
                            value:
                                '${plan.macros.proteinG}g · ${plan.macros.carbsG}g · ${plan.macros.fatG}g',
                            sub: plan.dietMode.label,
                            color: AppTheme.orange,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: _PreviewStat(
                            label: 'Nước nền',
                            value:
                                '${(plan.baseWaterMl / 1000).toStringAsFixed(1)} L',
                            sub: '33 ml/kg',
                            color: AppTheme.blue,
                          ),
                        ),
                        Expanded(
                          child: _PreviewStat(
                            label: 'Tập luyện',
                            value:
                                '${plan.recommendedWorkoutMinutesPerDay} phút · ~${plan.recommendedDailyBurnKcal} kcal',
                            sub: '${plan.recommendedSessionsPerWeek} buổi/tuần',
                            color: AppTheme.purple,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      plan.adaptiveExplanation,
                      style: TextStyle(
                        fontSize: 12,
                        height: 1.4,
                        color: textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  key: const ValueKey('apply_adaptive_goal_btn'),
                  onPressed: _saving ? null : () => _apply(user),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.primary,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  child: _saving
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Text(
                          'Áp dụng ngay',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PreviewStat extends StatelessWidget {
  const _PreviewStat({
    required this.label,
    required this.value,
    required this.sub,
    required this.color,
  });

  final String label;
  final String value;
  final String sub;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: AppTheme.textSecondaryOf(context),
          ),
        ),
        const SizedBox(height: 2),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            value,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
        ),
        Text(
          sub,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 10.5,
            color: AppTheme.textSecondaryOf(context),
          ),
        ),
      ],
    );
  }
}
