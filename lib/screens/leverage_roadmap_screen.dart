import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/auth_scope.dart';
import '../data/exercise_catalog_source.dart';
import '../data/leverage_progression_graph.dart';
import '../data/workout_repository.dart';
import '../design_system/design_system.dart';
import '../models/calisthenics_models.dart';
import '../models/workout.dart';
import '../services/audio_service.dart';
import '../theme/app_theme.dart';
import 'active_workout_screen.dart';
import 'calisthenics_level_test_sheet.dart';
import 'exercise_detail_sheet.dart';

/// Mở màn hình Sơ đồ cây kỹ năng trực quan kèm hình mini.
void openLeverageRoadmapScreen(
  BuildContext context,
  WorkoutRepository workout, {
  LeveragePillar initialPillar = LeveragePillar.push,
}) {
  AudioService().playTap();
  HapticFeedback.selectionClick();
  Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => LeverageRoadmapScreen(
        workout: workout,
        initialPillar: initialPillar,
      ),
    ),
  );
}

class LeverageRoadmapScreen extends StatefulWidget {
  const LeverageRoadmapScreen({
    super.key,
    required this.workout,
    this.initialPillar = LeveragePillar.push,
  });

  final WorkoutRepository workout;
  final LeveragePillar initialPillar;

  @override
  State<LeverageRoadmapScreen> createState() => _LeverageRoadmapScreenState();
}

class _LeverageRoadmapScreenState extends State<LeverageRoadmapScreen> {
  late LeveragePillar _pillar;

  @override
  void initState() {
    super.initState();
    _pillar = widget.initialPillar;
  }

  void _openNodeSessionSheet(
    BuildContext context,
    ExerciseItem exercise,
    LeverageNodeMeta meta,
    ProgressionReadiness readiness,
  ) {
    final user = AuthScope.maybeOf(context, listen: false)?.currentUser;
    final session = LeverageProgressionGraph.buildSessionForExercise(exercise);
    final workoutObj = session.toWorkout(weightKg: user?.weightKg);
    final color = Color(readiness.colorValue);

    AudioService().playTap();
    HapticFeedback.selectionClick();

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) {
        final surface = AppTheme.surfaceOf(sheetCtx);
        final bg = AppTheme.backgroundOf(sheetCtx);
        final textPrimary = AppTheme.textPrimaryOf(sheetCtx);
        final textSecondary = AppTheme.textSecondaryOf(sheetCtx);

        return Container(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
          decoration: BoxDecoration(
            color: surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 42,
                  height: 4,
                  decoration: BoxDecoration(
                    color: textSecondary.withValues(alpha: 0.3),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: Image.asset(
                      exercise.imageAsset,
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
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: color.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            '${meta.grade.label} · ${readiness.labelVi}',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: color,
                            ),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          exercise.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 16.5,
                            fontWeight: FontWeight.w800,
                            color: textPrimary,
                          ),
                        ),
                        Text(
                          meta.targetStandard,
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
              Text(
                'Buổi tập gợi ý (${session.exercises.length} bài · ${workoutObj.durationMinutes} phút)',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                  color: textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              for (final drill in session.exercises)
                Padding(
                  padding: const EdgeInsets.only(bottom: 7),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () {
                      final target =
                          ExerciseCatalogSource.instance.byId(drill.exerciseId);
                      if (target != null) {
                        showExerciseDetailSheet(
                          sheetCtx,
                          exercise: target,
                          userWeightKg: user?.weightKg,
                        );
                      }
                    },
                    child: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: bg,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Row(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: Image.asset(
                              drill.imageAsset,
                              width: 42,
                              height: 42,
                              cacheWidth: 120,
                              fit: BoxFit.cover,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              drill.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: textPrimary,
                              ),
                            ),
                          ),
                          Text(
                            drill.reps,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                              color: HFColors.primaryOf(sheetCtx),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => showExerciseDetailSheet(
                        sheetCtx,
                        exercise: exercise,
                        userWeightKg: user?.weightKg,
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: HFColors.primaryOf(sheetCtx),
                        side: BorderSide(
                          color: HFColors.primary.withValues(alpha: 0.35),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      child: const Text(
                        'Cách tập',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: ElevatedButton.icon(
                      onPressed: () {
                        Navigator.pop(sheetCtx);
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => ActiveWorkoutScreen(
                              repository: widget.workout,
                              workout: workoutObj,
                              exercises: session.toExerciseMaps(),
                              initialRestSeconds: session.restSeconds,
                            ),
                          ),
                        );
                      },
                      icon: const Icon(Icons.play_arrow_rounded, size: 20),
                      label: const Text(
                        'Tập ngay',
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: HFColors.primary,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(vertical: 13),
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
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final bg = AppTheme.backgroundOf(context);
    final surface = AppTheme.surfaceOf(context);
    final textPrimary = AppTheme.textPrimaryOf(context);
    final textSecondary = AppTheme.textSecondaryOf(context);
    final isDark = AppTheme.isDark(context);

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: bg,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        title: Text(
          'Sơ đồ cây kỹ năng',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: textPrimary,
          ),
        ),
        iconTheme: IconThemeData(color: textPrimary),
        actions: [
          TextButton.icon(
            key: const ValueKey('roadmap_retest_btn'),
            onPressed: () =>
                showCalisthenicsLevelTestSheet(context, widget.workout),
            icon: const Icon(Icons.tune_rounded, size: 17),
            label: const Text(
              'Chọn mốc',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
            style: TextButton.styleFrom(
              foregroundColor: HFColors.primaryOf(context),
            ),
          ),
        ],
      ),
      body: ListenableBuilder(
        listenable: widget.workout,
        builder: (context, _) {
          final records = widget.workout.calisthenicsRecords;
          final tree = LeverageProgressionGraph.visualTreeFor(_pillar);
          final userGrade = records.effectiveGradeFor(_pillar);

          return Column(
            children: [
              // Thanh chọn 4 cây chính gọn nhẹ
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
                child: Row(
                  children: [
                    for (final p in LeveragePillar.values)
                      Expanded(
                        child: Padding(
                          padding: EdgeInsets.only(
                            right: p == LeveragePillar.legs ? 0 : 8,
                          ),
                          child: InkWell(
                            key: ValueKey('tree_tab_${p.id}'),
                            borderRadius: BorderRadius.circular(14),
                            onTap: () {
                              HapticFeedback.selectionClick();
                              setState(() => _pillar = p);
                            },
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 180),
                              padding: const EdgeInsets.symmetric(vertical: 9),
                              decoration: BoxDecoration(
                                color: _pillar == p
                                    ? HFColors.primary
                                    : surface,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: _pillar == p
                                      ? HFColors.primary
                                      : HFColors.borderOf(context),
                                ),
                              ),
                              child: Column(
                                children: [
                                  Text(
                                    p.shortLabelVi,
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w800,
                                      color: _pillar == p
                                          ? Colors.white
                                          : textPrimary,
                                    ),
                                  ),
                                  const SizedBox(height: 1),
                                  Text(
                                    records.effectiveGradeFor(p).label,
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w800,
                                      color: _pillar == p
                                          ? Colors.white.withValues(alpha: 0.9)
                                          : Color(
                                              records
                                                  .effectiveGradeFor(p)
                                                  .colorValue,
                                            ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),

              // Chú giải gọn 1 hàng
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 14,
                  runSpacing: 4,
                  children: [
                    for (final r in ProgressionReadiness.values)
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: Color(r.colorValue),
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 5),
                          Text(
                            r.labelVi,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: textSecondary,
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ),

              // Sơ đồ cây phân nhánh thật (Bezier branches + mini thumbnails)
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 32),
                  children: [
                    for (var i = 0; i < tree.tiers.length; i++) ...[
                      if (i > 0) ...[
                        SizedBox(
                          height: 28,
                          child: CustomPaint(
                            painter: _TreeBranchPainter(
                              fromCount: tree.tiers[i - 1].nodeIds.length,
                              toCount: tree.tiers[i].nodeIds.length,
                              activeColor: HFColors.primary,
                              inactiveColor: isDark
                                  ? Colors.white.withValues(alpha: 0.16)
                                  : HFColors.borderOf(context),
                              leftActive: _isNodeReached(
                                tree.tiers[i].nodeIds.first,
                                userGrade,
                              ),
                              rightActive: tree.tiers[i].nodeIds.length > 1
                                  ? _isNodeReached(
                                      tree.tiers[i].nodeIds.last,
                                      userGrade,
                                    )
                                  : _isNodeReached(
                                      tree.tiers[i].nodeIds.first,
                                      userGrade,
                                    ),
                            ),
                          ),
                        ),
                        if (tree.tiers[i - 1].nodeIds.length == 1 &&
                            tree.tiers[i].nodeIds.length == 2)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Center(
                                    child: Text(
                                      tree.leftBranchLabel,
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w800,
                                        color: HFColors.primaryOf(context),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Center(
                                    child: Text(
                                      tree.rightBranchLabel,
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w800,
                                        color: isDark
                                            ? HFColors.emeraldDarkAccent
                                            : HFColors.tealDeep,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                      _buildTierRow(
                        context,
                        tree.tiers[i],
                        userGrade,
                      ),
                    ],
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  bool _isNodeReached(String exerciseId, LeverageGrade userGrade) {
    final meta = LeverageProgressionGraph.metaForId(exerciseId);
    if (meta == null) return false;
    return meta.grade.index <= userGrade.index + 1;
  }

  Widget _buildTierRow(
    BuildContext context,
    VisualTreeTier tier,
    LeverageGrade userGrade,
  ) {
    if (tier.nodeIds.length == 1) {
      final id = tier.nodeIds.first;
      final ex = ExerciseCatalogSource.instance.byId(id);
      if (ex == null) return const SizedBox.shrink();
      return Center(
        child: SizedBox(
          width: 248,
          child: _buildNodeCard(context, ex, userGrade, compact: false),
        ),
      );
    }

    return Row(
      children: [
        for (var j = 0; j < tier.nodeIds.length; j++) ...[
          if (j > 0) const SizedBox(width: 12),
          Expanded(
            child: Builder(
              builder: (context) {
                final ex = ExerciseCatalogSource.instance.byId(tier.nodeIds[j]);
                if (ex == null) return const SizedBox.shrink();
                return _buildNodeCard(context, ex, userGrade, compact: true);
              },
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildNodeCard(
    BuildContext context,
    ExerciseItem ex,
    LeverageGrade userGrade, {
    required bool compact,
  }) {
    final meta = LeverageProgressionGraph.metaFor(ex);
    final readiness = LeverageBiomechanics.evaluateReadiness(
      exerciseGrade: meta.grade,
      userPillarGrade: userGrade,
    );
    final statusColor = Color(readiness.colorValue);
    final isLocked = readiness == ProgressionReadiness.needsFoundation;
    final isDark = AppTheme.isDark(context);
    final surface = AppTheme.surfaceOf(context);
    final textPrimary = AppTheme.textPrimaryOf(context);
    final textSecondary = AppTheme.textSecondaryOf(context);

    final shortTarget = meta.targetStandard
        .replaceAll(' chuẩn form', '')
        .replaceAll(' chuẩn', '');

    return Opacity(
      opacity: isLocked ? 0.68 : 1.0,
      child: Material(
        color: surface,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          key: ValueKey('tree_node_${ex.id}'),
          borderRadius: BorderRadius.circular(18),
          onTap: () => _openNodeSessionSheet(context, ex, meta, readiness),
          child: Container(
            padding: EdgeInsets.all(compact ? 9 : 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: readiness == ProgressionReadiness.nextMilestone
                    ? statusColor
                    : statusColor.withValues(alpha: isDark ? 0.36 : 0.25),
                width:
                    readiness == ProgressionReadiness.nextMilestone ? 1.8 : 1.2,
              ),
              boxShadow: AppTheme.softShadow(opacity: isDark ? 0.08 : 0.04),
            ),
            child: Row(
              children: [
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Image.asset(
                        ex.imageAsset,
                        width: compact ? 44 : 52,
                        height: compact ? 44 : 52,
                        cacheWidth: 140,
                        fit: BoxFit.cover,
                      ),
                    ),
                    Positioned(
                      right: -4,
                      top: -4,
                      child: Container(
                        width: 18,
                        height: 18,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: statusColor,
                          shape: BoxShape.circle,
                          border: Border.all(color: surface, width: 1.5),
                        ),
                        child: Icon(
                          readiness == ProgressionReadiness.mastered
                              ? Icons.check_rounded
                              : readiness == ProgressionReadiness.nextMilestone
                                  ? Icons.bolt_rounded
                                  : Icons.lock_rounded,
                          size: 10.5,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 1.5,
                            ),
                            decoration: BoxDecoration(
                              color: statusColor.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              meta.grade.label,
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w900,
                                color: statusColor,
                              ),
                            ),
                          ),
                          const SizedBox(width: 5),
                          Expanded(
                            child: Text(
                              shortTarget,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 10.5,
                                color: textSecondary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        ex.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: compact ? 12 : 13,
                          height: 1.2,
                          fontWeight: FontWeight.w800,
                          color: textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Vẽ đường nhánh cong Bezier nối giữa các tầng của sơ đồ cây kỹ năng.
class _TreeBranchPainter extends CustomPainter {
  const _TreeBranchPainter({
    required this.fromCount,
    required this.toCount,
    required this.activeColor,
    required this.inactiveColor,
    required this.leftActive,
    required this.rightActive,
  });

  final int fromCount;
  final int toCount;
  final Color activeColor;
  final Color inactiveColor;
  final bool leftActive;
  final bool rightActive;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    Paint p(bool active) => Paint()
      ..color = active ? activeColor : inactiveColor
      ..strokeWidth = active ? 2.4 : 1.8
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    if (fromCount == 1 && toCount == 1) {
      canvas.drawLine(Offset(w / 2, 0), Offset(w / 2, h), p(leftActive));
      return;
    }

    if (fromCount == 1 && toCount == 2) {
      final start = Offset(w / 2, 0);
      final leftEnd = Offset(w * 0.24, h);
      final rightEnd = Offset(w * 0.76, h);

      final leftPath = Path()
        ..moveTo(start.dx, start.dy)
        ..cubicTo(
          start.dx,
          h * 0.55,
          leftEnd.dx,
          h * 0.45,
          leftEnd.dx,
          leftEnd.dy,
        );
      final rightPath = Path()
        ..moveTo(start.dx, start.dy)
        ..cubicTo(
          start.dx,
          h * 0.55,
          rightEnd.dx,
          h * 0.45,
          rightEnd.dx,
          rightEnd.dy,
        );

      canvas.drawPath(leftPath, p(leftActive));
      canvas.drawPath(rightPath, p(rightActive));
      return;
    }

    // 2 -> 2 parallel vertical branches
    canvas.drawLine(Offset(w * 0.24, 0), Offset(w * 0.24, h), p(leftActive));
    canvas.drawLine(Offset(w * 0.76, 0), Offset(w * 0.76, h), p(rightActive));
  }

  @override
  bool shouldRepaint(covariant _TreeBranchPainter old) =>
      old.fromCount != fromCount ||
      old.toCount != toCount ||
      old.leftActive != leftActive ||
      old.rightActive != rightActive ||
      old.activeColor != activeColor ||
      old.inactiveColor != inactiveColor;
}
