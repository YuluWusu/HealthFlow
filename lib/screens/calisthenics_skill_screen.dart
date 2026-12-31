import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/auth_scope.dart';
import '../data/calisthenics_catalog.dart';
import '../data/exercise_catalog_source.dart';
import '../data/leverage_progression_graph.dart';
import '../data/workout_repository.dart';
import '../design_system/design_system.dart';
import '../models/calisthenics_models.dart';
import '../models/workout.dart';
import '../services/audio_service.dart';
import '../theme/app_theme.dart';
import '../widgets/adaptive_layout.dart';
import 'active_workout_screen.dart';
import 'calisthenics_timer_screen.dart';
import 'exercise_detail_sheet.dart';

/// Màn hình lộ trình Kỹ năng theo bậc & chu kỳ 14 ngày/level + Biến thể nâng cấp.
class CalisthenicsSkillScreen extends StatefulWidget {
  const CalisthenicsSkillScreen({
    super.key,
    required this.repository,
    required this.tree,
  });

  final WorkoutRepository repository;
  final CalisthenicsSkillTree tree;

  @override
  State<CalisthenicsSkillScreen> createState() =>
      _CalisthenicsSkillScreenState();
}

class _CalisthenicsSkillScreenState extends State<CalisthenicsSkillScreen> {
  late String _expandedStepId;
  int? _selectedDayOverride;

  @override
  void initState() {
    super.initState();
    final current = widget.repository.calisthenicsRecords
        .currentFocusStep(widget.tree);
    _expandedStepId = current.id;
  }

  Future<void> _startDaySession(
    BuildContext context,
    SkillProgressionStep step,
    int dayNumber,
  ) async {
    final user = AuthScope.of(context, listen: false).currentUser;
    final dayPlan = step.buildDayPlan(dayNumber);
    final workoutObj = Workout(
      id: '${step.id}_day_$dayNumber',
      name: '${widget.tree.name} · Ngày $dayNumber/14',
      durationMinutes: dayPlan.estimatedMinutes,
      caloriesBurned: (dayPlan.estimatedMinutes * dayPlan.averageMet * 1.1)
          .round()
          .clamp(35, 900),
      intensity: WorkoutIntensity.intense,
      category: 'Kỹ năng',
      met: dayPlan.averageMet,
      exerciseCount: dayPlan.exercises.length,
      description: '${step.name} · ${dayPlan.focusLabel}',
      imageAsset: dayPlan.exercises.isNotEmpty
          ? dayPlan.exercises.first.imageAsset
          : widget.tree.imageAsset,
    );

    AudioService().playTap();
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => ActiveWorkoutScreen(
          repository: widget.repository,
          workout: workoutObj,
          exercises: dayPlan.toExerciseMaps(),
          initialRestSeconds: 55,
          onSessionCompleted: (log) async {
            if (user == null) return;
            final didLevelUp = await widget.repository.completeSkillTrainingDay(
              user.id,
              step: step,
              dayNumber: dayNumber,
            );
            if (!context.mounted) return;
            ScaffoldMessenger.of(context)
              ..hideCurrentSnackBar()
              ..showSnackBar(
                SnackBar(
                  behavior: SnackBarBehavior.floating,
                  backgroundColor: didLevelUp ? Color(widget.tree.accentColorValue) : null,
                  content: Text(
                    didLevelUp
                        ? '🎉 Chúc mừng! Hoàn thành 14/14 ngày — Bạn đã mở khóa "${step.name}"!'
                        : 'Đã hoàn thành Ngày $dayNumber/14 của ${step.name}.',
                  ),
                ),
              );
          },
        ),
      ),
    );
  }

  void _openTimerForStep(SkillProgressionStep step) {
    AudioService().playTap();
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => CalisthenicsTimerScreen(
          repository: widget.repository,
          initialMode:
              step.isHold ? CalisthenicsMode.staticHold : CalisthenicsMode.emom,
          initialMovementName: step.name,
          initialTargetValue: step.targetValue,
          prKey: widget.tree.prKey,
          met: step.met,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final accent = Color(widget.tree.accentColorValue);
    final isLandscape = AdaptiveLayout.isLandscape(context);
    final user = AuthScope.of(context).currentUser;

    return Scaffold(
      backgroundColor: AppTheme.backgroundOf(context),
      appBar: AppBar(
        toolbarHeight: isLandscape ? 46 : kToolbarHeight,
        backgroundColor: AppTheme.surfaceOf(context),
        foregroundColor: AppTheme.textPrimaryOf(context),
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        title: Text(
          widget.tree.name,
          style: TextStyle(
            color: AppTheme.textPrimaryOf(context),
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: widget.repository,
          builder: (context, _) {
            final records = widget.repository.calisthenicsRecords;
            final coreSteps = widget.tree.coreSteps;
            final masterSteps = widget.tree.masterUpgrades;
            final unlockedCount = records.unlockedCountForTree(widget.tree);

            final headerCard = Container(
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                color: AppTheme.surfaceOf(context),
                borderRadius: BorderRadius.circular(22),
                boxShadow: AppTheme.softShadow(opacity: 0.06),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    height: 122,
                    width: double.infinity,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        Image.asset(
                          widget.tree.bannerAsset,
                          fit: BoxFit.cover,
                          cacheWidth: 960,
                          errorBuilder: (_, _, _) => Container(color: accent),
                        ),
                        DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.centerLeft,
                              end: Alignment.centerRight,
                              colors: [
                                accent.withValues(alpha: 0.92),
                                accent.withValues(alpha: 0.55),
                              ],
                            ),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.all(16),
                          child: Row(
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(14),
                                child: Image.asset(
                                  widget.tree.imageAsset,
                                  width: 62,
                                  height: 62,
                                  cacheWidth: 160,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, _, _) => Container(
                                    width: 62,
                                    height: 62,
                                    color: Colors.white24,
                                    child: const Icon(
                                      Icons.fitness_center_rounded,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      widget.tree.vietnameseTitle,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 17,
                                        fontWeight: FontWeight.bold,
                                        color: Colors.white,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      widget.tree.summary,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: Colors.white,
                                        height: 1.35,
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
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                    child: Row(
                      children: [
                        Expanded(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(6),
                            child: LinearProgressIndicator(
                              value: unlockedCount / widget.tree.steps.length,
                              minHeight: 7,
                              backgroundColor: accent.withValues(alpha: 0.14),
                              valueColor: AlwaysStoppedAnimation(accent),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Text(
                          '$unlockedCount/${widget.tree.steps.length} cấp độ',
                          style: TextStyle(
                            color: accent,
                            fontSize: 12.5,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );

            Widget buildStepCard(SkillProgressionStep step) {
              final unlocked = records.isUnlocked(step.id);
              final playable = records.isStepPlayable(widget.tree, step);
              final completedDays = records.completedDaysForStep(step.id);
              final isExpanded = _expandedStepId == step.id;
              final activeDay = isExpanded
                  ? (_selectedDayOverride ?? records.nextPendingDay(step))
                  : records.nextPendingDay(step);

              return _ProgressionStepCard(
                step: step,
                accent: accent,
                unlocked: unlocked,
                playable: playable,
                isExpanded: isExpanded,
                completedDays: completedDays,
                selectedDay: activeDay,
                onTapExpand: () {
                  setState(() {
                    if (_expandedStepId == step.id) {
                      _expandedStepId = '';
                    } else {
                      _expandedStepId = step.id;
                      _selectedDayOverride = null;
                    }
                  });
                },
                onSelectDay: (d) => setState(() => _selectedDayOverride = d),
                onStartDay: () => _startDaySession(context, step, activeDay),
                onOpenTimer: () => _openTimerForStep(step),
                onToggleUnlock: user == null
                    ? null
                    : () {
                        HapticFeedback.selectionClick();
                        AudioService().playTap();
                        widget.repository
                            .toggleSkillStepUnlocked(user.id, step.id);
                      },
              );
            }

            final stepWidgets = <Widget>[
              Text(
                'Lộ trình từng cấp độ (14 ngày / level)',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.textPrimaryOf(context),
                ),
              ),
              const SizedBox(height: 10),
              for (final step in coreSteps) buildStepCard(step),
              if (masterSteps.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(
                  'Biến thể nâng cấp (Sau khi đạt Full Form)',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.textPrimaryOf(context),
                  ),
                ),
                const SizedBox(height: 10),
                for (final step in masterSteps) buildStepCard(step),
              ],
            ];

            if (isLandscape) {
              return AdaptiveTwoPane(
                padding: const EdgeInsets.fromLTRB(18, 10, 18, 20),
                leftFlex: 5,
                rightFlex: 6,
                left: headerCard,
                right: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: stepWidgets,
                ),
              );
            }

            return ListView(
              key: const ValueKey('cali_skill_steps_scroll'),
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
              children: [
                headerCard,
                const SizedBox(height: 16),
                ...stepWidgets,
              ],
            );
          },
        ),
      ),
    );
  }
}

class _ProgressionStepCard extends StatelessWidget {
  const _ProgressionStepCard({
    required this.step,
    required this.accent,
    required this.unlocked,
    required this.playable,
    required this.isExpanded,
    required this.completedDays,
    required this.selectedDay,
    required this.onTapExpand,
    required this.onSelectDay,
    required this.onStartDay,
    required this.onOpenTimer,
    required this.onToggleUnlock,
  });

  final SkillProgressionStep step;
  final Color accent;
  final bool unlocked;
  final bool playable;
  final bool isExpanded;
  final Set<int> completedDays;
  final int selectedDay;
  final VoidCallback onTapExpand;
  final ValueChanged<int> onSelectDay;
  final VoidCallback onStartDay;
  final VoidCallback onOpenTimer;
  final VoidCallback? onToggleUnlock;

  @override
  Widget build(BuildContext context) {
    final dayCount = completedDays.length;
    final dayPlan = step.buildDayPlan(selectedDay);

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: AppTheme.surfaceOf(context),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: unlocked
              ? accent
              : isExpanded
                  ? accent.withValues(alpha: 0.5)
                  : Colors.transparent,
          width: 1.4,
        ),
        boxShadow: AppTheme.softShadow(opacity: 0.03),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            key: ValueKey('skill_step_header_${step.id}'),
            borderRadius: BorderRadius.circular(18),
            onTap: onTapExpand,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Image.asset(
                          resolveMovementImage(step.exerciseId),
                          width: 44,
                          height: 44,
                          cacheWidth: 120,
                          fit: BoxFit.cover,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Container(
                        width: 24,
                        height: 24,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: unlocked
                              ? accent
                              : playable
                                  ? accent.withValues(alpha: 0.14)
                                  : HFColors.borderOf(context),
                          shape: BoxShape.circle,
                        ),
                        child: unlocked
                            ? const Icon(
                                Icons.check_rounded,
                                color: Colors.white,
                                size: 14,
                              )
                            : !playable
                                ? Icon(
                                    Icons.lock_outline_rounded,
                                    color: AppTheme.textSecondaryOf(context),
                                    size: 13,
                                  )
                                : Text(
                                    '${step.level}',
                                    style: TextStyle(
                                      color: accent,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 11.5,
                                    ),
                                  ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              step.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: playable || unlocked
                                    ? AppTheme.textPrimaryOf(context)
                                    : AppTheme.textSecondaryOf(context),
                                fontSize: 15,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Text(
                              '${step.targetStandard} · $dayCount/${step.requiredDays} ngày',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: unlocked ? accent : AppTheme.textSecondaryOf(context),
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Builder(
                        builder: (context) {
                          final meta =
                              LeverageProgressionGraph.metaForId(step.exerciseId);
                          final stepGrade = step.grade ?? meta?.grade;
                          if (stepGrade == null) return const SizedBox.shrink();
                          final color = Color(stepGrade.colorValue);
                          return Container(
                            margin: const EdgeInsets.only(right: 6),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: color.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              stepGrade.label,
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w900,
                                color: color,
                              ),
                            ),
                          );
                        },
                      ),
                      if (step.isMasterUpgrade)
                        Container(
                          margin: const EdgeInsets.only(right: 6),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: AppTheme.orange.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Text(
                            'Nâng cấp',
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.bold,
                              color: AppTheme.orange,
                            ),
                          ),
                        ),
                      Icon(
                        isExpanded
                            ? Icons.keyboard_arrow_up_rounded
                            : Icons.keyboard_arrow_down_rounded,
                        color: AppTheme.textSecondaryOf(context),
                      ),
                    ],
                  ),
                  if (!playable && !unlocked) ...[
                    const SizedBox(height: 6),
                    Text(
                      'Cần vượt qua cấp độ trước (đủ 14 ngày hoặc đánh dấu đạt) để mở chính thức.',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: AppTheme.textSecondaryOf(context),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          if (isExpanded) ...[
            Divider(height: 1, color: HFColors.borderOf(context)),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (step.formCues.isNotEmpty) ...[
                    Text(
                      step.formCues.first,
                      style: TextStyle(
                        color: AppTheme.textSecondaryOf(context),
                        fontSize: 12.5,
                        height: 1.35,
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
                  Text(
                    'Lịch tập 14 ngày lên cấp',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.textPrimaryOf(context),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (var d = 1; d <= step.requiredDays; d++)
                        Builder(
                          builder: (context) {
                            final isDone = completedDays.contains(d);
                            final isCurrent = d == selectedDay;
                            return GestureDetector(
                              key: ValueKey('skill_${step.id}_day_$d'),
                              onTap: () => onSelectDay(d),
                              child: Container(
                                width: 40,
                                height: 30,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: isCurrent
                                      ? accent
                                      : isDone
                                          ? accent.withValues(alpha: 0.16)
                                          : AppTheme.backgroundOf(context),
                                  borderRadius: BorderRadius.circular(9),
                                  border: Border.all(
                                    color: isCurrent
                                        ? accent
                                        : isDone
                                            ? accent.withValues(alpha: 0.45)
                                            : HFColors.borderOf(context),
                                  ),
                                ),
                                child: Text(
                                  isDone ? '✓$d' : 'N$d',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                    color: isCurrent
                                        ? Colors.white
                                        : isDone
                                            ? accent
                                            : AppTheme.textPrimaryOf(context),
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppTheme.backgroundOf(context),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Ngày $selectedDay/${step.requiredDays} · ${dayPlan.focusLabel}',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.bold,
                            color: accent,
                          ),
                        ),
                        const SizedBox(height: 6),
                        for (final drill in dayPlan.exercises)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(10),
                              onTap: () {
                                final ex = ExerciseCatalogSource.instance
                                    .byId(drill.exerciseId);
                                if (ex != null) {
                                  final user = AuthScope.maybeOf(
                                    context,
                                    listen: false,
                                  )?.currentUser;
                                  showExerciseDetailSheet(
                                    context,
                                    exercise: ex,
                                    userWeightKg: user?.weightKg,
                                  );
                                }
                              },
                              child: Row(
                                children: [
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(8),
                                    child: Image.asset(
                                      drill.imageAsset,
                                      width: 36,
                                      height: 36,
                                      cacheWidth: 100,
                                      fit: BoxFit.cover,
                                    ),
                                  ),
                                  const SizedBox(width: 9),
                                  Expanded(
                                    child: Text(
                                      drill.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        color: AppTheme.textPrimaryOf(context),
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    drill.reps,
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                      color: accent,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      ElevatedButton.icon(
                        key: ValueKey('skill_train_day_${step.id}'),
                        onPressed: playable ? onStartDay : onOpenTimer,
                        icon: const Icon(Icons.play_arrow_rounded, size: 18),
                        label: Text(
                          playable
                              ? 'Tập Ngày $selectedDay/${step.requiredDays}'
                              : 'Tập thử đồng hồ',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 12.5,
                          ),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: accent,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          visualDensity: VisualDensity.compact,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                      if (playable)
                        OutlinedButton.icon(
                          onPressed: onOpenTimer,
                          icon: const Icon(Icons.timer_outlined, size: 16),
                          label: const Text(
                            'Bấm giờ giữ',
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 12,
                            ),
                          ),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppTheme.textPrimaryOf(context),
                            side: const BorderSide(color: Colors.black12),
                            visualDensity: VisualDensity.compact,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                      if (onToggleUnlock != null)
                        OutlinedButton.icon(
                          onPressed: onToggleUnlock,
                          icon: Icon(
                            unlocked
                                ? Icons.check_circle_rounded
                                : Icons.radio_button_unchecked_rounded,
                            size: 16,
                          ),
                          label: Text(
                            unlocked ? 'Đã đạt' : 'Đánh dấu đạt',
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 12,
                            ),
                          ),
                          style: OutlinedButton.styleFrom(
                            foregroundColor:
                                unlocked ? accent : AppTheme.textSecondaryOf(context),
                            side: BorderSide(
                              color: unlocked ? accent : Colors.black12,
                            ),
                            visualDensity: VisualDensity.compact,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Bảng Kỷ lục cá nhân (sáng, tối giản).
Future<void> showCalisthenicsPrBoardSheet(
  BuildContext context,
  WorkoutRepository repository,
) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: AppTheme.surfaceOf(context),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => _CalisthenicsPrBoardSheet(repository: repository),
  );
}

class _CalisthenicsPrBoardSheet extends StatelessWidget {
  const _CalisthenicsPrBoardSheet({required this.repository});

  final WorkoutRepository repository;

  Future<void> _editPr(
    BuildContext context,
    PrDefinition def,
    int current,
    String userId,
  ) async {
    final updated = await showDialog<int>(
      context: context,
      builder: (_) => _EditPrDialog(definition: def, initialValue: current),
    );
    if (updated == null || !context.mounted) return;
    final isNew = await repository.updatePersonalRecord(
      userId,
      key: def.key,
      value: updated,
      isHold: def.isHold,
    );
    if (isNew) {
      await AudioService().playSuccess();
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = AuthScope.of(context).currentUser;

    return ListenableBuilder(
      listenable: repository,
      builder: (context, _) {
        final records = repository.calisthenicsRecords;
        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.75,
          minChildSize: 0.5,
          maxChildSize: 0.92,
          builder: (context, scrollCtrl) {
            return ListView(
              controller: scrollCtrl,
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.black12,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Kỷ lục cá nhân',
                  style: TextStyle(
                    color: AppTheme.textPrimaryOf(context),
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 12),
                for (final def in CalisthenicsCatalog.prDefinitions)
                  Builder(
                    builder: (context) {
                      final val =
                          records.valueOf(def.key, isHold: def.isHold);
                      return Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        decoration: BoxDecoration(
                          color: AppTheme.backgroundOf(context),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: ListTile(
                          onTap: user == null
                              ? null
                              : () => _editPr(context, def, val, user.id),
                          title: Text(
                            def.title,
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 14.5,
                              color: AppTheme.textPrimaryOf(context),
                            ),
                          ),
                          subtitle: Text(
                            def.subtitle,
                            style: TextStyle(
                              fontSize: 12,
                              color: AppTheme.textSecondaryOf(context),
                            ),
                          ),
                          trailing: Text(
                            val > 0 ? def.formatValue(val) : 'Nhập >',
                            style: TextStyle(
                              color: val > 0
                                  ? AppTheme.primary
                                  : AppTheme.textSecondaryOf(context),
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
              ],
            );
          },
        );
      },
    );
  }
}

class _EditPrDialog extends StatefulWidget {
  const _EditPrDialog({
    required this.definition,
    required this.initialValue,
  });

  final PrDefinition definition;
  final int initialValue;

  @override
  State<_EditPrDialog> createState() => _EditPrDialogState();
}

class _EditPrDialogState extends State<_EditPrDialog> {
  late final TextEditingController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(
      text: widget.initialValue > 0 ? '${widget.initialValue}' : '',
    );
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _submit() {
    final parsed = int.tryParse(_ctrl.text.trim());
    if (parsed == null || parsed < 0 || parsed > 5000) return;
    Navigator.of(context).pop(parsed);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.definition.title),
      content: TextField(
        controller: _ctrl,
        autofocus: true,
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        onSubmitted: (_) => _submit(),
        decoration: InputDecoration(
          labelText:
              widget.definition.isHold ? 'Số giây giữ được' : 'Số lần tối đa',
          suffixText: widget.definition.isHold ? 'giây' : 'lần',
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Hủy'),
        ),
        ElevatedButton(
          onPressed: _submit,
          child: const Text('Lưu'),
        ),
      ],
    );
  }
}
