import 'package:flutter/material.dart';

import '../data/auth_scope.dart';
import '../data/calisthenics_catalog.dart';
import '../data/workout_repository.dart';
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
        Color(0xFF059669),
        Color(0xFFECFDF5),
      ),
      CalisthenicsMode.tabata: (
        Icons.local_fire_department_rounded,
        Color(0xFFEA580C),
        Color(0xFFFFF7ED),
      ),
      CalisthenicsMode.amrap: (
        Icons.loop_rounded,
        Color(0xFF2563EB),
        Color(0xFFEFF6FF),
      ),
      CalisthenicsMode.staticHold: (
        Icons.self_improvement_rounded,
        Color(0xFF7C3AED),
        Color(0xFFF5F3FF),
      ),
      CalisthenicsMode.pyramid: (
        Icons.signal_cellular_alt_rounded,
        Color(0xFF0D9488),
        Color(0xFFF0FDFA),
      ),
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Bấm giờ tập',
          style: TextStyle(
            fontSize: 16.5,
            fontWeight: FontWeight.bold,
            color: lightHeader ? Colors.white : AppTheme.textPrimary,
          ),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 86,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: CalisthenicsMode.values.length,
            separatorBuilder: (_, _) => const SizedBox(width: 10),
            itemBuilder: (context, index) {
              final mode = CalisthenicsMode.values[index];
              final (icon, color, tint) = visuals[mode]!;
              return Material(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                child: InkWell(
                  key: ValueKey('cali_mode_card_${mode.id}'),
                  borderRadius: BorderRadius.circular(18),
                  onTap: () {
                    AudioService().playTap();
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
                    width: 126,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(18),
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [tint, Colors.white],
                      ),
                      border: Border.all(color: color.withValues(alpha: 0.25)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          width: 28,
                          height: 28,
                          decoration: BoxDecoration(
                            color: color.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(9),
                          ),
                          child: Icon(icon, color: color, size: 17),
                        ),
                        const Spacer(),
                        Text(
                          mode.shortTitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppTheme.textPrimary,
                            fontSize: 13.5,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          mode.subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppTheme.textSecondary,
                            fontSize: 11,
                          ),
                        ),
                      ],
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
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: AppTheme.softShadow(opacity: 0.05),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: 68,
            width: double.infinity,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Image.asset(
                  'assets/images/exercise/bg_street_lifting.png',
                  fit: BoxFit.cover,
                  cacheWidth: 960,
                  errorBuilder: (_, _, _) =>
                      Container(color: const Color(0xFF0369A1)),
                ),
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.centerLeft,
                      end: Alignment.centerRight,
                      colors: [Color(0xDC0F172A), Color(0x660284C7)],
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
                                  ? 'Đang đeo thêm +${addedWeightKg.round()}kg · Tự động tăng Calo ACSM'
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
                        label: Text(w == 0 ? 'Bodyweight (0kg)' : '+${w.round()}kg'),
                        selected: addedWeightKg == w,
                        onSelected: (_) => onChanged(w),
                        selectedColor: const Color(0xFF0284C7),
                        backgroundColor: AppTheme.background,
                        showCheckmark: false,
                        side: BorderSide.none,
                        visualDensity: VisualDensity.compact,
                        labelStyle: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.bold,
                          color: addedWeightKg == w
                              ? Colors.white
                              : AppTheme.textPrimary,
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
          borderRadius: BorderRadius.circular(18),
          child: SizedBox(
            height: 92,
            width: double.infinity,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Image.asset(
                  'assets/images/exercise/bg_skill_mastery.png',
                  fit: BoxFit.cover,
                  cacheWidth: 960,
                  errorBuilder: (_, _, _) =>
                      Container(color: const Color(0xFF4F46E5)),
                ),
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.centerLeft,
                      end: Alignment.centerRight,
                      colors: isDynamic
                          ? const [Color(0xDC0C4A6E), Color(0x73EA580C)]
                          : const [Color(0xD9312E81), Color(0x66EA580C)],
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

              return GestureDetector(
                key: ValueKey('cali_skill_card_${tree.id}'),
                onTap: () {
                  AudioService().playTap();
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
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: accent.withValues(alpha: 0.16)),
                    boxShadow: AppTheme.softShadow(opacity: 0.04),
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
                                    style: const TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.bold,
                                      color: AppTheme.textPrimary,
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
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppTheme.textPrimary,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            if (upgradesText.isNotEmpty) ...[
                              const SizedBox(height: 2),
                              Text(
                                'Nâng cấp: $upgradesText',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: AppTheme.textSecondary,
                                ),
                              ),
                            ],
                            const SizedBox(height: 7),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(4),
                              child: LinearProgressIndicator(
                                value: unlocked / total,
                                minHeight: 5,
                                backgroundColor: accent.withValues(alpha: 0.12),
                                valueColor: AlwaysStoppedAnimation(accent),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 6),
                      const Icon(
                        Icons.chevron_right_rounded,
                        color: AppTheme.textSecondary,
                      ),
                    ],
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
  const UnifiedSupplementaryWorkoutsList({
    super.key,
    required this.workout,
  });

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
              return GestureDetector(
                key: ValueKey('supp_workout_${preset.id}'),
                onTap: () => openWorkoutDetailScreen(
                  context,
                  workout,
                  wObj,
                  presetExercises: preset.exercises,
                ),
                child: Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: const Color(0xFF7C3AED).withValues(alpha: 0.14),
                    ),
                    boxShadow: AppTheme.softShadow(opacity: 0.04),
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
                                    style: const TextStyle(
                                      fontSize: 14.5,
                                      fontWeight: FontWeight.bold,
                                      color: AppTheme.textPrimary,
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
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppTheme.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${wObj.durationMinutes} phút · ${preset.exercises.length} bài bổ trợ · ~${wObj.caloriesBurned} kcal',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF7C3AED),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 6),
                      const Icon(
                        Icons.chevron_right_rounded,
                        color: AppTheme.textSecondary,
                      ),
                    ],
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
  const UnifiedCustomWorkoutCard({
    super.key,
    required this.workout,
  });

  final WorkoutRepository workout;

  @override
  Widget build(BuildContext context) {
    final count = workout.customPlans.length;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: AppTheme.softShadow(opacity: 0.05),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF0EA5E9), Color(0xFF2BB673)],
                  ),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.tune_rounded,
                  color: Colors.white,
                  size: 21,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Tự tạo Kéo / Đẩy & Tạ',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    Text(
                      count > 0
                          ? 'Đã lưu $count bài tập riêng'
                          : 'Tự ghép hít đất, kéo xà, bổ trợ skill & thêm tạ +kg',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppTheme.textSecondary,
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
                    backgroundColor: const Color(0xFF0284C7),
                    foregroundColor: Colors.white,
                    elevation: 0,
                    minimumSize: const Size.fromHeight(44),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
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
                    foregroundColor: const Color(0xFF0284C7),
                    side: BorderSide(
                      color: const Color(0xFF0284C7).withValues(alpha: 0.35),
                    ),
                    minimumSize: const Size.fromHeight(44),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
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

/// Thẻ nổi bật mở màn hình AI Coach Camera (Real-time Pose Detection) ngay trong tab Tập luyện.
class AiPoseCoachBannerCard extends StatelessWidget {
  const AiPoseCoachBannerCard({
    super.key,
    this.compact = false,
  });

  final bool compact;

  void _openLivePose(
    BuildContext context, {
    PoseExerciseType initial = PoseExerciseType.pushup,
  }) {
    AudioService().playTap();
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => LivePoseScreen(initialExercise: initial),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const ValueKey('open_ai_pose_coach_card'),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF0F172A),
            Color(0xFF064E3B),
            Color(0xFF059669),
          ],
          stops: [0.0, 0.58, 1.0],
        ),
        borderRadius: BorderRadius.circular(compact ? 18 : 22),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF059669).withValues(alpha: 0.24),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: const ValueKey('open_ai_pose_coach_btn'),
          borderRadius: BorderRadius.circular(compact ? 18 : 22),
          onTap: () => _openLivePose(context),
          child: Padding(
            padding: EdgeInsets.all(compact ? 13 : 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: compact ? 40 : 46,
                      height: compact ? 40 : 46,
                      decoration: BoxDecoration(
                        color: const Color(0xFF10B981).withValues(alpha: 0.22),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: const Color(0xFF34D399).withValues(
                            alpha: 0.45,
                          ),
                        ),
                      ),
                      child: Icon(
                        Icons.center_focus_strong_rounded,
                        color: const Color(0xFF6EE7B7),
                        size: compact ? 22 : 25,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 7,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF10B981),
                                  borderRadius: BorderRadius.circular(7),
                                ),
                                child: const Text(
                                  'LIVE 30 FPS',
                                  style: TextStyle(
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w900,
                                    color: Colors.white,
                                    letterSpacing: 0.5,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              const Flexible(
                                child: Text(
                                  'ML Kit Pose · On-Device',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFFA7F3D0),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'AI Camera — Đếm Rep & Chấm Form',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: compact ? 14.5 : 16,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.14),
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
                SizedBox(height: compact ? 8 : 11),
                Text(
                  'Vẽ khung xương thời gian thực, đo góc khuỷu & lưng-hông cho Hít đất và giữ tĩnh Front Lever.',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: compact ? 11.5 : 12.5,
                    height: 1.35,
                    color: Colors.white.withValues(alpha: 0.84),
                  ),
                ),
                if (!compact) ...[
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      _QuickPoseChip(
                        icon: Icons.fitness_center_rounded,
                        label: 'Hít đất (Push-up)',
                        onTap: () => _openLivePose(
                          context,
                          initial: PoseExerciseType.pushup,
                        ),
                      ),
                      _QuickPoseChip(
                        icon: Icons.straighten_rounded,
                        label: 'Front Lever Hold',
                        onTap: () => _openLivePose(
                          context,
                          initial: PoseExerciseType.frontLever,
                        ),
                      ),
                    ],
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
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(11),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(11),
          border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: const Color(0xFF6EE7B7)),
            const SizedBox(width: 5),
            Text(
              label,
              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
