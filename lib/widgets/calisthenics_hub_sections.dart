import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/auth_scope.dart';
import '../data/calisthenics_catalog.dart';
import '../data/workout_repository.dart';
import '../design_system/design_system.dart';
import '../features/pose_vision/data/pose_exercise_catalog.dart';
import '../features/pose_vision/models/pose_exercise_config.dart';
import '../features/pose_vision/models/pose_metrics.dart';
import '../features/pose_vision/screens/live_pose_screen.dart';
import '../models/calisthenics_models.dart';
import '../screens/calisthenics_builder_sheet.dart';
import '../screens/calisthenics_skill_screen.dart';
import '../screens/calisthenics_timer_screen.dart';
import '../screens/custom_workout_screens.dart';
import '../screens/workout_screen.dart';
import '../services/audio_service.dart';
import '../theme/app_theme.dart';

/// Thanh bấm giờ nhanh 5 chế độ (EMOM, Tabata, AMRAP, Giữ tĩnh, Tháp Reps)
/// phối màu rực rỡ, có chiều sâu thể thao.
class CalisthenicsModesStrip extends StatelessWidget {
  const CalisthenicsModesStrip({
    super.key,
    required this.workout,
    this.lightHeader = false,
  });

  final WorkoutRepository workout;
  final bool lightHeader;

  @override
  Widget build(BuildContext context) {
    const visuals = <CalisthenicsMode, (IconData, Color, Color)>{
      CalisthenicsMode.emom: (
        Icons.av_timer_rounded,
        HFColors.primary,
        HFColors.mint,
      ),
      CalisthenicsMode.tabata: (
        Icons.local_fire_department_rounded,
        HFColors.calorie,
        HFColors.calorieTint,
      ),
      CalisthenicsMode.amrap: (
        Icons.loop_rounded,
        HFColors.hydrationDeep,
        HFColors.hydrationTint,
      ),
      CalisthenicsMode.staticHold: (
        Icons.self_improvement_rounded,
        HFColors.relaxation,
        HFColors.relaxationTint,
      ),
      CalisthenicsMode.pyramid: (
        Icons.signal_cellular_alt_rounded,
        HFColors.tealDeep,
        HFColors.activityTint,
      ),
    };

    final textPrimary = HFColors.textPrimaryOf(context);
    final textSecondary = HFColors.textSecondaryOf(context);
    final isDark = HFColors.isDark(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Bấm giờ tập',
          style: TextStyle(
            fontFamily: HFTypography.fontFamily,
            fontSize: 16.5,
            fontWeight: FontWeight.bold,
            color: lightHeader ? Colors.white : textPrimary,
          ),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 92,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            itemCount: CalisthenicsMode.values.length,
            separatorBuilder: (_, _) => const SizedBox(width: 10),
            itemBuilder: (context, index) {
              final mode = CalisthenicsMode.values[index];
              final (icon, color, tint) = visuals[mode]!;
              final cardSurface = HFColors.surfaceOf(context);
              final startColor = isDark
                  ? Color.alphaBlend(color.withValues(alpha: 0.16), cardSurface)
                  : tint;
              return HFPressScale(
                pressedScale: 0.95,
                child: Material(
                  color: cardSurface,
                  borderRadius: BorderRadius.circular(22),
                  child: InkWell(
                    key: ValueKey('cali_mode_card_${mode.id}'),
                    borderRadius: BorderRadius.circular(22),
                    onTap: () {
                      AudioService().playTap();
                      HapticFeedback.selectionClick();
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => CalisthenicsTimerScreen(
                            repository: workout,
                            initialMode: mode,
                          ),
                        ),
                      );
                    },
                    child: Container(
                      width: 128,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 11,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(22),
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [startColor, cardSurface],
                        ),
                        border: Border.all(
                          color: color.withValues(alpha: isDark ? 0.28 : 0.20),
                        ),
                        boxShadow: HFShadows.soft(isDark: isDark),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            width: 32,
                            height: 32,
                            decoration: BoxDecoration(
                              color: color.withValues(alpha: isDark ? 0.22 : 0.15),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(icon, color: color, size: 17),
                          ),
                          const Spacer(),
                          Text(
                            mode.shortTitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: HFTypography.fontFamily,
                              color: textPrimary,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            mode.subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: HFTypography.fontFamily,
                              color: textSecondary,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

/// Banner Street-Lifting + Thanh chọn tạ đeo thêm (+kg) tác động lên công thức Calo ACSM.
class StreetLiftingWeightCard extends StatelessWidget {
  const StreetLiftingWeightCard({
    super.key,
    required this.addedWeightKg,
    required this.onChanged,
  });

  final double addedWeightKg;
  final ValueChanged<double> onChanged;

  static const List<double> _presets = [0, 5, 10, 15, 20, 30];

  @override
  Widget build(BuildContext context) {
    final isDark = HFColors.isDark(context);
    final surface = HFColors.surfaceOf(context);
    final chipBg = isDark ? HFColors.darkSurfaceElevated : HFColors.softMint;
    final textPrimary = HFColors.textPrimaryOf(context);

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: HFColors.borderOf(context)),
        boxShadow: HFShadows.soft(isDark: isDark),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: 70,
            width: double.infinity,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Image.asset(
                  'assets/images/exercise/bg_street_lifting.png',
                  fit: BoxFit.cover,
                  cacheWidth: 960,
                  errorBuilder: (_, _, _) =>
                      const DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: HFColors.emeraldHeroGradient,
                        ),
                      ),
                ),
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.centerLeft,
                      end: Alignment.centerRight,
                      colors: [Color(0xDE075A40), Color(0x9916865B)],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Basic & Street-Lifting',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 14.5,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Text(
                              addedWeightKg > 0
                                  ? 'Đang đeo thêm +${addedWeightKg.round()}kg'
                                  : 'Chọn tạ đeo thêm cho Kéo xà, Dip, Squat',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 11.5,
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
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final w in _presets)
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ChoiceChip(
                        key: ValueKey('street_lifting_weight_${w.round()}'),
                        label: Text(
                          w == 0 ? 'Bodyweight (0kg)' : '+${w.round()}kg',
                        ),
                        selected: addedWeightKg == w,
                        onSelected: (_) => onChanged(w),
                        selectedColor: HFColors.primary,
                        backgroundColor: chipBg,
                        showCheckmark: false,
                        side: BorderSide.none,
                        visualDensity: VisualDensity.compact,
                        labelStyle: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.bold,
                          color: addedWeightKg == w
                              ? Colors.white
                              : textPrimary,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Danh sách Cây Kỹ năng lộ trình 14 ngày/level + Biến thể nâng cấp
/// (hỗ trợ tách biệt giữa Skill Tĩnh và Skill Động Freestyle).
class UnifiedSkillCardsList extends StatelessWidget {
  const UnifiedSkillCardsList({
    super.key,
    required this.workout,
    this.isDynamic = false,
  });

  final WorkoutRepository workout;
  final bool isDynamic;

  @override
  Widget build(BuildContext context) {
    final records = workout.calisthenicsRecords;
    final trees = isDynamic
        ? CalisthenicsCatalog.dynamicSkillTrees
        : CalisthenicsCatalog.staticSkillTrees;
    final bannerTitle = isDynamic
        ? 'Skill Động (Freestyle) · 14 ngày / Level'
        : 'Skill Tĩnh · Lộ trình 14 ngày / Level';
    final bannerSubtitle = isDynamic
        ? 'Swing 180/360, Ollie, Baby Giant, Geinger — lộ trình tuần tự & an toàn.'
        : 'Hoàn thành 14 ngày tập từng bước để tự động lên cấp & mở biến thể nâng cao.';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(22),
          child: SizedBox(
            height: 94,
            width: double.infinity,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Image.asset(
                  'assets/images/exercise/bg_skill_mastery.png',
                  fit: BoxFit.cover,
                  cacheWidth: 960,
                  errorBuilder: (_, _, _) =>
                      const DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: HFColors.emeraldHeroGradient,
                        ),
                      ),
                ),
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.centerLeft,
                      end: Alignment.centerRight,
                      colors: isDynamic
                          ? const [Color(0xDD075A40), Color(0x9938A995)]
                          : const [Color(0xE0075A40), Color(0x9916865B)],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        bannerTitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        bannerSubtitle,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 11.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        for (final tree in trees)
          Builder(
            builder: (context) {
              final accent = Color(tree.accentColorValue);
              final unlocked = records.unlockedCountForTree(tree);
              final total = tree.steps.length;
              final focusStep = records.currentFocusStep(tree);
              final focusDays = records.completedDayCount(focusStep.id);
              final upgradesText = tree.masterUpgrades
                  .map((m) => m.name)
                  .take(3)
                  .join(' · ');
              final surface = AppTheme.surfaceOf(context);
              final textPrimary = AppTheme.textPrimaryOf(context);
              final textSecondary = AppTheme.textSecondaryOf(context);
              final isDark = AppTheme.isDark(context);

              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Material(
                  color: surface,
                  borderRadius: BorderRadius.circular(18),
                  child: InkWell(
                    key: ValueKey('cali_skill_card_${tree.id}'),
                    borderRadius: BorderRadius.circular(18),
                    onTap: () {
                      AudioService().playTap();
                      HapticFeedback.selectionClick();
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => CalisthenicsSkillScreen(
                            repository: workout,
                            tree: tree,
                          ),
                        ),
                      );
                    },
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: accent.withValues(alpha: isDark ? 0.28 : 0.16),
                        ),
                        boxShadow: AppTheme.softShadow(
                          opacity: isDark ? 0.14 : 0.04,
                        ),
                      ),
                      child: Row(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(14),
                            child: Image.asset(
                              tree.imageAsset,
                              width: 60,
                              height: 60,
                              cacheWidth: 160,
                              fit: BoxFit.cover,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        tree.name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 15,
                                          fontWeight: FontWeight.bold,
                                          color: textPrimary,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      '$unlocked/$total bậc',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.bold,
                                        color: accent,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Đang tập: ${focusStep.name} ($focusDays/14 ngày)',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: textPrimary,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                if (upgradesText.isNotEmpty) ...[
                                  const SizedBox(height: 2),
                                  Text(
                                    'Nâng cấp: $upgradesText',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: textSecondary,
                                    ),
                                  ),
                                ],
                                const SizedBox(height: 7),
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(4),
                                  child: LinearProgressIndicator(
                                    value: unlocked / total,
                                    minHeight: 5,
                                    backgroundColor:
                                        accent.withValues(alpha: 0.12),
                                    valueColor: AlwaysStoppedAnimation(accent),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 6),
                          Icon(
                            Icons.chevron_right_rounded,
                            color: textSecondary,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
      ],
    );
  }
}

/// DẠNG 2: Danh sách bài tập Bổ trợ Kỹ năng chuyên biệt (Planche, Front Lever, Back Lever...).
class UnifiedSupplementaryWorkoutsList extends StatelessWidget {
  const UnifiedSupplementaryWorkoutsList({super.key, required this.workout});

  final WorkoutRepository workout;

  @override
  Widget build(BuildContext context) {
    final user = AuthScope.of(context, listen: false).currentUser;
    final presets = CalisthenicsCatalog.supplementaryWorkouts;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final preset in presets)
          Builder(
            builder: (context) {
              final wObj = preset.toWorkout(weightKg: user?.weightKg);
              final done = workout.isCompletedToday(wObj.id);
              final surface = AppTheme.surfaceOf(context);
              final textPrimary = AppTheme.textPrimaryOf(context);
              final textSecondary = AppTheme.textSecondaryOf(context);
              final isDark = AppTheme.isDark(context);
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Material(
                  color: surface,
                  borderRadius: BorderRadius.circular(18),
                  child: InkWell(
                    key: ValueKey('supp_workout_${preset.id}'),
                    borderRadius: BorderRadius.circular(18),
                    onTap: () {
                      HapticFeedback.selectionClick();
                      openWorkoutDetailScreen(
                        context,
                        workout,
                        wObj,
                        presetExercises: preset.exercises,
                      );
                    },
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(
                          color: const Color(0xFF0D9488)
                              .withValues(alpha: isDark ? 0.28 : 0.16),
                        ),
                        boxShadow: HFShadows.soft(isDark: isDark),
                      ),
                      child: Row(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(14),
                            child: Image.asset(
                              wObj.imageAsset ??
                                  'assets/images/exercise/workout_unified.png',
                              width: 60,
                              height: 60,
                              cacheWidth: 160,
                              fit: BoxFit.cover,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        preset.title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 14.5,
                                          fontWeight: FontWeight.bold,
                                          color: textPrimary,
                                        ),
                                      ),
                                    ),
                                    if (done)
                                      const Icon(
                                        Icons.check_circle_rounded,
                                        size: 17,
                                        color: AppTheme.primary,
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  preset.subtitle,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: textSecondary,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '${wObj.durationMinutes} phút · ${preset.exercises.length} bài bổ trợ · ~${wObj.caloriesBurned} kcal',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                    color: isDark
                                        ? HFColors.emeraldDarkAccent
                                        : HFColors.tealDeep,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 6),
                          Icon(
                            Icons.chevron_right_rounded,
                            color: textSecondary,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
      ],
    );
  }
}

/// Khối Bài tập tự tạo gộp gọn 2 trong 1 (Tạo nhanh Kéo/Đẩy & Tạ + Danh sách đã lưu).
class UnifiedCustomWorkoutCard extends StatelessWidget {
  const UnifiedCustomWorkoutCard({super.key, required this.workout});

  final WorkoutRepository workout;

  @override
  Widget build(BuildContext context) {
    final count = workout.customPlans.length;
    final isDark = HFColors.isDark(context);
    final textPrimary = HFColors.textPrimaryOf(context);
    final textSecondary = HFColors.textSecondaryOf(context);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: HFColors.surfaceOf(context),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: HFColors.borderOf(context)),
        boxShadow: HFShadows.soft(isDark: isDark),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: isDark
                      ? HFColors.primary.withValues(alpha: 0.20)
                      : HFColors.mint,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.tune_rounded,
                  color: HFColors.primaryOf(context),
                  size: 21,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Tự tạo Kéo / Đẩy & Tạ',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.bold,
                        color: textPrimary,
                      ),
                    ),
                    Text(
                      count > 0 ? 'Đã lưu $count bài tập riêng' : 'Tự ghép hít đất, kéo xà, bổ trợ skill & thêm tạ +kg',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        color: textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  key: const ValueKey('open_cali_builder_banner'),
                  onPressed: () {
                    AudioService().playTap();
                    showCalisthenicsBuilderSheet(context, workout);
                  },
                  icon: const Icon(Icons.add_rounded, size: 19),
                  label: const Text(
                    'Tạo nhanh',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: HFColors.primary,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    minimumSize: const Size.fromHeight(44),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => openCustomWorkoutListScreen(context),
                  icon: const Icon(Icons.list_alt_rounded, size: 18),
                  label: Text(
                    count > 0 ? 'Đã lưu ($count)' : 'Danh sách',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: HFColors.primaryOf(context),
                    side: BorderSide(
                      color: HFColors.primary.withValues(alpha: 0.35),
                    ),
                    minimumSize: const Size.fromHeight(44),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Thẻ truy cập nhanh Camera tập luyện (Đếm nhịp, giữ thế & nhắc chỉnh tư thế Offline).
class AiPoseCoachBannerCard extends StatelessWidget {
  const AiPoseCoachBannerCard({super.key, this.compact = false});

  final bool compact;

  void _openLivePose(
    BuildContext context, {
    PoseExerciseType initial = PoseExerciseType.pushup,
  }) {
    AudioService().playTap();
    HapticFeedback.selectionClick();
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => LivePoseScreen(initialExercise: initial),
      ),
    );
  }

  static IconData _iconForExercise(PoseExerciseType type) {
    return switch (PoseExerciseCatalog.configFor(type).group) {
      PoseExerciseGroup.push => Icons.fitness_center_rounded,
      PoseExerciseGroup.pull => Icons.sports_gymnastics_rounded,
      PoseExerciseGroup.legs => Icons.accessibility_new_rounded,
      PoseExerciseGroup.core => Icons.timer_outlined,
      PoseExerciseGroup.conditioning => Icons.directions_run_rounded,
      PoseExerciseGroup.skill => Icons.straighten_rounded,
    };
  }

  @override
  Widget build(BuildContext context) {
    final isDark = HFColors.isDark(context);
    final textPrimary = HFColors.textPrimaryOf(context);
    final textSecondary = HFColors.textSecondaryOf(context);
    final accentTint = AppTheme.tintOf(
      context,
      AppTheme.lightGreen,
      AppTheme.primary,
    );

    return Container(
      key: const ValueKey('open_ai_pose_coach_card'),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: HFColors.glassGradientColorsOf(context),
        ),
        borderRadius: BorderRadius.circular(compact ? 20 : 24),
        border: Border.all(
          color: HFColors.primary.withValues(alpha: isDark ? 0.32 : 0.20),
        ),
        boxShadow: HFShadows.soft(isDark: isDark),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: const ValueKey('open_ai_pose_coach_btn'),
          borderRadius: BorderRadius.circular(compact ? 20 : 24),
          onTap: () => _openLivePose(context),
          child: Padding(
            padding: EdgeInsets.all(compact ? 13 : 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: compact ? 42 : 46,
                      height: compact ? 42 : 46,
                      decoration: BoxDecoration(
                        color: accentTint,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Icon(
                        Icons.videocam_rounded,
                        color: AppTheme.primary,
                        size: 23,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Camera tập luyện & Đếm nhịp',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: compact ? 15 : 16.5,
                              fontWeight: FontWeight.w800,
                              color: textPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      width: 34,
                      height: 34,
                      decoration: const BoxDecoration(
                        color: AppTheme.primary,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.arrow_forward_rounded,
                        color: Colors.white,
                        size: 18,
                      ),
                    ),
                  ],
                ),
                SizedBox(height: compact ? 8 : 10),
                Text(
                  'Đếm nhịp Hít đất, Squat, Kéo xà, bấm giờ Plank & nhắc chỉnh tư thế qua loa.',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: compact ? 11.5 : 12.5,
                    height: 1.38,
                    color: textSecondary,
                  ),
                ),
                if (!compact) ...[
                  const SizedBox(height: 12),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    physics: const BouncingScrollPhysics(),
                    child: Row(
                      children: [
                        for (final type
                            in PoseExerciseCatalog.featuredQuickTypes)
                          Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: _QuickPoseChip(
                              icon: _iconForExercise(type),
                              label: type.shortLabel,
                              onTap: () => _openLivePose(context, initial: type),
                            ),
                          ),
                        _QuickPoseChip(
                          icon: Icons.grid_view_rounded,
                          label: 'Tất cả (${PoseExerciseType.values.length})',
                          onTap: () => _openLivePose(context),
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
    );
  }
}

class _QuickPoseChip extends StatelessWidget {
  const _QuickPoseChip({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = AppTheme.isDark(context);
    final bg = AppTheme.backgroundOf(context);
    final textColor = AppTheme.textPrimaryOf(context);
    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(11),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(11),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(11),
            border: Border.all(
              color: isDark
                  ? Colors.white.withValues(alpha: 0.10)
                  : AppTheme.primary.withValues(alpha: 0.16),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 14, color: AppTheme.primary),
              const SizedBox(width: 5),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: textColor,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
