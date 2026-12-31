import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/app_scope.dart';
import '../data/auth_scope.dart';
import '../data/exercise_catalog_source.dart';
import '../data/leverage_progression_graph.dart';
import '../design_system/design_system.dart';
import '../models/calisthenics_models.dart';
import '../models/workout.dart';
import '../theme/app_theme.dart';
import '../utils/workout_calculator.dart';

/// Mở bảng hướng dẫn chi tiết cho một [ExerciseItem].
Future<void> showExerciseDetailSheet(
  BuildContext context, {
  required ExerciseItem exercise,
  double? userWeightKg,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _ExerciseDetailSheet(
      exercise: exercise,
      userWeightKg: userWeightKg,
    ),
  );
}

/// Mở bảng hướng dẫn từ `Map<String, dynamic>` trong danh sách động tác.
Future<void> showExerciseDetailByMap(
  BuildContext context,
  Map<String, dynamic> rawExercise, {
  double? userWeightKg,
}) {
  final id = rawExercise['id']?.toString() ?? '';
  final name = rawExercise['name']?.toString() ?? 'Bài tập';
  final found = (id.isNotEmpty
          ? ExerciseCatalogSource.instance.findByNameOrId(id)
          : null) ??
      ExerciseCatalogSource.instance.findByNameOrId(name);

  final rawImg = rawExercise['image']?.toString() ?? '';
  final fallbackImg = (rawImg.isNotEmpty && rawImg != kUnifiedWorkoutImage)
      ? rawImg
      : resolveMovementImage(id);

  final item = found ??
      ExerciseItem(
        id: id.isEmpty ? name : id,
        name: name,
        muscleGroup: rawExercise['muscleGroup']?.toString() ?? 'Toàn thân',
        defaultReps: rawExercise['reps']?.toString() ?? 'x12',
        met: (rawExercise['met'] as num?)?.toDouble() ?? 5.0,
        imageAsset: fallbackImg,
        steps: const [
          'Khởi động kỹ các khớp cổ tay, vai và hông trước khi vào hiệp chính.',
          'Giữ lưng thẳng tự nhiên, siết chặt cơ lõi trong suốt quá trình thực hiện động tác.',
          'Thực hiện pha phát lực dứt khoát và pha hạ người chậm khoảng 2 giây để tối ưu kích thích cơ.',
        ],
        breathingTip:
            'Thở ra bằng miệng khi dùng lực chính, hít vào bằng mũi khi trở về vị trí ban đầu.',
        commonMistake:
            'Thực hiện quá nhanh theo quán tính hoặc nín thở lâu làm tăng nhịp tim đột ngột.',
      );

  return showExerciseDetailSheet(
    context,
    exercise: item,
    userWeightKg: userWeightKg,
  );
}

class _ExerciseDetailSheet extends StatelessWidget {
  const _ExerciseDetailSheet({
    required this.exercise,
    this.userWeightKg,
  });

  final ExerciseItem exercise;
  final double? userWeightKg;

  @override
  Widget build(BuildContext context) {
    final weight = (userWeightKg != null && userWeightKg! > 0)
        ? userWeightKg!
        : 60.0;
    final kcal1m = WorkoutCalculator.estimateCalories(
      met: exercise.met,
      weightKg: weight,
      durationSeconds: 60,
    );
    final kcal3m = WorkoutCalculator.estimateCalories(
      met: exercise.met,
      weightKg: weight,
      durationSeconds: 180,
    );
    final kcal5m = WorkoutCalculator.estimateCalories(
      met: exercise.met,
      weightKg: weight,
      durationSeconds: 300,
    );

    return DraggableScrollableSheet(
      initialChildSize: 0.84,
      minChildSize: 0.55,
      maxChildSize: 0.94,
      expand: false,
      builder: (context, scrollController) {
        return Container(
          decoration: BoxDecoration(
            color: AppTheme.surfaceOf(context),
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: Column(
            children: [
              const SizedBox(height: 10),
              Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.black12,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              Expanded(
                child: ListView(
                  controller: scrollController,
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
                  children: [
                    // Ảnh minh họa
                    Container(
                      height: 200,
                      decoration: BoxDecoration(
                        color: AppTheme.backgroundOf(context),
                        borderRadius: BorderRadius.circular(22),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          Padding(
                            padding: const EdgeInsets.all(12),
                            child: Image.asset(
                              exercise.imageAsset,
                              fit: BoxFit.contain,
                              errorBuilder: (_, _, _) => const Center(
                                child: Icon(
                                  Icons.fitness_center_rounded,
                                  size: 64,
                                  color: AppTheme.primary,
                                ),
                              ),
                            ),
                          ),
                          Positioned(
                            top: 12,
                            left: 12,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: AppTheme.primary,
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                exercise.difficulty.label,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ),
                          if (exercise.source == 'wger')
                            Positioned(
                              top: 12,
                              right: 12,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color: AppTheme.blue,
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: const Text(
                                  'Thư viện mở rộng',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Tên & tên tiếng Anh
                    Text(
                      exercise.name,
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.textPrimaryOf(context),
                      ),
                    ),
                    if (exercise.englishName.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        exercise.englishName,
                        style: TextStyle(
                          fontSize: 13.5,
                          color: AppTheme.textSecondaryOf(context),
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),

                    // Nhóm cơ tác động & dụng cụ
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _chip(
                          Icons.accessibility_new_rounded,
                          'Chính: ${exercise.muscleGroup}',
                          AppTheme.primary,
                        ),
                        for (final sub in exercise.secondaryMuscles)
                          _chip(
                            Icons.bolt_rounded,
                            sub,
                            AppTheme.blue,
                          ),
                        _chip(
                          Icons.handyman_outlined,
                          exercise.equipment,
                          AppTheme.textSecondaryOf(context),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),

                    // Hồ sơ đòn bẩy, cấp độ A-H+ & liên kết chuỗi tiến trình
                    Builder(
                      builder: (context) {
                        final user =
                            AuthScope.maybeOf(context, listen: false)?.currentUser;
                        final appData = AppScope.maybeOf(context, listen: false);
                        final meta = LeverageProgressionGraph.metaFor(exercise);
                        final userPillarGrade = appData
                                ?.workout.calisthenicsRecords
                                .effectiveGradeFor(meta.pillar) ??
                            LeverageGrade.a;
                        final readiness =
                            LeverageBiomechanics.evaluateReadiness(
                          exerciseGrade: meta.grade,
                          userPillarGrade: userPillarGrade,
                        );
                        final gradeColor = Color(meta.grade.colorValue);
                        final readinessColor = Color(readiness.colorValue);
                        final prereqs =
                            LeverageProgressionGraph.prerequisitesOf(exercise.id);
                        final regression =
                            LeverageProgressionGraph.regressionOf(exercise.id);
                        final progression =
                            LeverageProgressionGraph.progressionOf(exercise.id);
                        final isDark = AppTheme.isDark(context);

                        void openLinked(ExerciseItem target) {
                          HapticFeedback.selectionClick();
                          final nav = Navigator.of(context);
                          nav.pop();
                          showExerciseDetailSheet(
                            nav.context,
                            exercise: target,
                            userWeightKg: userWeightKg ?? user?.weightKg,
                          );
                        }

                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: isDark
                                    ? gradeColor.withValues(alpha: 0.12)
                                    : gradeColor.withValues(alpha: 0.06),
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: gradeColor.withValues(alpha: 0.25),
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 9,
                                          vertical: 3,
                                        ),
                                        decoration: BoxDecoration(
                                          color: gradeColor,
                                          borderRadius:
                                              BorderRadius.circular(8),
                                        ),
                                        child: Text(
                                          'Hạng ${meta.grade.label}',
                                          style: const TextStyle(
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w900,
                                            color: Colors.white,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      if (meta.targetStandard.isNotEmpty)
                                        Expanded(
                                          child: Text(
                                            meta.targetStandard,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w700,
                                              color:
                                                  AppTheme.textPrimaryOf(context),
                                            ),
                                          ),
                                        )
                                      else
                                        const Spacer(),
                                      const SizedBox(width: 6),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 3,
                                        ),
                                        decoration: BoxDecoration(
                                          color: readinessColor
                                              .withValues(alpha: 0.14),
                                          borderRadius:
                                              BorderRadius.circular(8),
                                        ),
                                        child: Text(
                                          readiness.labelVi,
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w700,
                                            color: readinessColor,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    meta.biomechanicsCue,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 12.2,
                                      height: 1.35,
                                      color: AppTheme.textSecondaryOf(context),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (prereqs.isNotEmpty) ...[
                              const SizedBox(height: 10),
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: [
                                  for (final p in prereqs)
                                    ActionChip(
                                      visualDensity: VisualDensity.compact,
                                      avatar: ClipRRect(
                                        borderRadius: BorderRadius.circular(6),
                                        child: Image.asset(
                                          p.imageAsset,
                                          width: 20,
                                          height: 20,
                                          cacheWidth: 64,
                                          fit: BoxFit.cover,
                                        ),
                                      ),
                                      label: Text(
                                        p.name,
                                        style: TextStyle(
                                          fontSize: 11.2,
                                          fontWeight: FontWeight.w600,
                                          color:
                                              AppTheme.textPrimaryOf(context),
                                        ),
                                      ),
                                      backgroundColor:
                                          AppTheme.backgroundOf(context),
                                      side: BorderSide(
                                        color: HFColors.borderOf(context),
                                      ),
                                      onPressed: () => openLinked(p),
                                    ),
                                ],
                              ),
                            ],
                            if (regression != null || progression != null) ...[
                              const SizedBox(height: 10),
                              Row(
                                children: [
                                  if (regression != null)
                                    Expanded(
                                      child: _chainNavButton(
                                        context,
                                        label: 'Bước dễ hơn',
                                        title: regression.name,
                                        imageAsset: regression.imageAsset,
                                        icon: Icons.arrow_back_rounded,
                                        color: HFColors.hydrationDeep,
                                        onTap: () => openLinked(regression),
                                      ),
                                    ),
                                  if (regression != null && progression != null)
                                    const SizedBox(width: 8),
                                  if (progression != null)
                                    Expanded(
                                      child: _chainNavButton(
                                        context,
                                        label: 'Bước nâng cấp',
                                        title: progression.name,
                                        imageAsset: progression.imageAsset,
                                        icon: Icons.arrow_forward_rounded,
                                        color: HFColors.primary,
                                        onTap: () => openLinked(progression),
                                      ),
                                    ),
                                ],
                              ),
                            ],
                            const SizedBox(height: 14),
                          ],
                        );
                      },
                    ),

                    // Ước tính năng lượng tiêu hao theo cân nặng
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppTheme.backgroundOf(context),
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Năng lượng đốt ước tính (cân nặng ${weight.toStringAsFixed(0)} kg)',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.textSecondaryOf(context),
                            ),
                          ),
                          const SizedBox(height: 10),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceAround,
                            children: [
                              _kcalPill('1 phút', '$kcal1m kcal'),
                              _kcalPill('3 phút', '$kcal3m kcal'),
                              _kcalPill('5 phút', '$kcal5m kcal'),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),

                    // Hướng dẫn các bước
                    if (exercise.steps.isNotEmpty) ...[
                      Text(
                        'Hướng dẫn thực hiện chuẩn',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.textPrimaryOf(context),
                        ),
                      ),
                      const SizedBox(height: 10),
                      for (var i = 0; i < exercise.steps.length; i++)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                width: 24,
                                height: 24,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: AppTheme.primary.withValues(alpha: 0.14),
                                  shape: BoxShape.circle,
                                ),
                                child: Text(
                                  '${i + 1}',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                    color: AppTheme.primary,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  exercise.steps[i],
                                  style: TextStyle(
                                    fontSize: 14,
                                    height: 1.45,
                                    color: AppTheme.textPrimaryOf(context),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      const SizedBox(height: 10),
                    ],

                    // Nhịp thở
                    if (exercise.breathingTip.isNotEmpty)
                      Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AppTheme.primary.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: AppTheme.primary.withValues(alpha: 0.25),
                          ),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(
                              Icons.air_rounded,
                              color: AppTheme.primary,
                              size: 20,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Cách hít thở đúng',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.bold,
                                      color: AppTheme.primary,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    exercise.breathingTip,
                                    style: TextStyle(
                                      fontSize: 13,
                                      height: 1.4,
                                      color: AppTheme.textPrimaryOf(context),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),

                    // Lỗi thường gặp
                    if (exercise.commonMistake.isNotEmpty)
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AppTheme.orange.withValues(alpha: 0.10),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: AppTheme.orange.withValues(alpha: 0.3),
                          ),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(
                              Icons.warning_amber_rounded,
                              color: AppTheme.orange,
                              size: 20,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Lỗi thường gặp cần tránh',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.bold,
                                      color: AppTheme.orange,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    exercise.commonMistake,
                                    style: TextStyle(
                                      fontSize: 13,
                                      height: 1.4,
                                      color: AppTheme.textPrimaryOf(context),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    const SizedBox(height: 20),
                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: ElevatedButton(
                        onPressed: () => Navigator.pop(context),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppTheme.primary,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(26),
                          ),
                        ),
                        child: const Text(
                          'Đã hiểu',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _chip(IconData icon, String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  Widget _kcalPill(String duration, String kcal) {
    return Column(
      children: [
        Text(
          kcal,
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: AppTheme.primary,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          duration,
          style: TextStyle(fontSize: 11.5, color: AppTheme.textSecondary),
        ),
      ],
    );
  }

  Widget _chainNavButton(
    BuildContext context, {
    required String label,
    required String title,
    required String imageAsset,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.09),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: color.withValues(alpha: 0.25)),
        ),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(9),
              child: Image.asset(
                imageAsset,
                width: 36,
                height: 36,
                cacheWidth: 100,
                fit: BoxFit.cover,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(icon, size: 12, color: color),
                      const SizedBox(width: 3),
                      Flexible(
                        child: Text(
                          label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            color: color,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 1),
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.8,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textPrimaryOf(context),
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
