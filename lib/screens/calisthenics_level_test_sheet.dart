import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/auth_scope.dart';
import '../data/calisthenics_catalog.dart';
import '../data/exercise_catalog_source.dart';
import '../data/workout_repository.dart';
import '../design_system/design_system.dart';
import '../models/calisthenics_models.dart';
import '../services/audio_service.dart';
import '../theme/app_theme.dart';
import 'active_workout_screen.dart';

class _LevelOption {
  const _LevelOption({
    required this.grade,
    required this.exerciseId,
    required this.title,
    required this.benchmark,
  });

  final LeverageGrade grade;
  final String exerciseId;
  final String title;
  final String benchmark;
}

const Map<LeveragePillar, List<_LevelOption>> _pillarOptions = {
  LeveragePillar.push: [
    _LevelOption(
      grade: LeverageGrade.a,
      exerciseId: 'wall_pushups',
      title: 'Mới bắt đầu',
      benchmark: 'Hít đất tường / gối',
    ),
    _LevelOption(
      grade: LeverageGrade.aPlus,
      exerciseId: 'pushups',
      title: 'Hít đất chuẩn',
      benchmark: '10–18 cái sạch',
    ),
    _LevelOption(
      grade: LeverageGrade.b,
      exerciseId: 'parallel_bar_dip',
      title: 'Xà kép & Kim cương',
      benchmark: '20+ hít đất / 8–12 Dip',
    ),
    _LevelOption(
      grade: LeverageGrade.c,
      exerciseId: 'tuck_planche_hold',
      title: 'Tuck Planche / Wall HSPU',
      benchmark: 'Tuck 10s hoặc Wall HSPU 5 cái',
    ),
    _LevelOption(
      grade: LeverageGrade.cPlus,
      exerciseId: 'adv_tuck_planche_hold',
      title: 'Adv. Tuck Planche',
      benchmark: 'Giữ phẳng lưng 8–12s',
    ),
    _LevelOption(
      grade: LeverageGrade.e,
      exerciseId: 'straddle_planche',
      title: 'Straddle Planche / 90°',
      benchmark: 'Giữ 5–8s hoặc 90° Push-Up',
    ),
    _LevelOption(
      grade: LeverageGrade.f,
      exerciseId: 'full_planche',
      title: 'Full Planche',
      benchmark: 'Thẳng người ≥ 5s',
    ),
  ],
  LeveragePillar.pull: [
    _LevelOption(
      grade: LeverageGrade.a,
      exerciseId: 'australian_pullup',
      title: 'Kéo ngang / Cửa',
      benchmark: 'Chưa kéo được xà đơn',
    ),
    _LevelOption(
      grade: LeverageGrade.aPlus,
      exerciseId: 'negative_pullup',
      title: 'Kéo xà đầu tiên',
      benchmark: '1–5 cái hoặc hạ chậm 5s',
    ),
    _LevelOption(
      grade: LeverageGrade.b,
      exerciseId: 'strict_pullup',
      title: 'Kéo xà nền tảng',
      benchmark: '8–12 cái sạch',
    ),
    _LevelOption(
      grade: LeverageGrade.bPlus,
      exerciseId: 'tuck_front_lever',
      title: 'Tuck Front Lever',
      benchmark: 'Giữ 12–18s · Chest-to-Bar',
    ),
    _LevelOption(
      grade: LeverageGrade.c,
      exerciseId: 'bar_muscle_up',
      title: 'Muscle-Up / Adv. Tuck FL',
      benchmark: '1–3 Muscle-Up sạch',
    ),
    _LevelOption(
      grade: LeverageGrade.d,
      exerciseId: 'straddle_front_lever',
      title: 'Straddle FL / Assisted OAP',
      benchmark: 'Straddle FL 6–10s',
    ),
    _LevelOption(
      grade: LeverageGrade.e,
      exerciseId: 'full_front_lever',
      title: 'Full FL / Kéo 1 tay',
      benchmark: 'Full FL ≥ 6s hoặc 1 OAP',
    ),
  ],
  LeveragePillar.core: [
    _LevelOption(
      grade: LeverageGrade.a,
      exerciseId: 'plank',
      title: 'Plank & Dead Bug',
      benchmark: 'Giữ Plank 45s không võng',
    ),
    _LevelOption(
      grade: LeverageGrade.aPlus,
      exerciseId: 'hollow_body_hold',
      title: 'Hollow & Tuck L-Sit',
      benchmark: 'Hollow 35s · Tuck L-Sit 15s',
    ),
    _LevelOption(
      grade: LeverageGrade.b,
      exerciseId: 'lsit_hold',
      title: 'Full L-Sit',
      benchmark: 'Giữ thẳng gối 15s',
    ),
    _LevelOption(
      grade: LeverageGrade.bPlus,
      exerciseId: 'dragon_flag_negative',
      title: 'Dragon Flag hạ chậm',
      benchmark: 'Hạ thẳng thân 4s',
    ),
    _LevelOption(
      grade: LeverageGrade.c,
      exerciseId: 'dragon_flag',
      title: 'Full Dragon Flag',
      benchmark: '3–5 cái thẳng thân',
    ),
    _LevelOption(
      grade: LeverageGrade.dPlus,
      exerciseId: 'vsit_hold',
      title: 'V-Sit Hold',
      benchmark: 'Giữ chữ V ≥ 10s',
    ),
  ],
  LeveragePillar.legs: [
    _LevelOption(
      grade: LeverageGrade.a,
      exerciseId: 'squat',
      title: 'Squat hai chân',
      benchmark: '20 cái sâu chuẩn',
    ),
    _LevelOption(
      grade: LeverageGrade.aPlus,
      exerciseId: 'assisted_pistol_squat',
      title: 'Chân đơn hỗ trợ',
      benchmark: 'Cossack & Assisted Pistol',
    ),
    _LevelOption(
      grade: LeverageGrade.b,
      exerciseId: 'pistol_squat',
      title: 'Pistol Squat',
      benchmark: '5+ cái mỗi bên',
    ),
    _LevelOption(
      grade: LeverageGrade.c,
      exerciseId: 'shrimp_squat',
      title: 'Shrimp Squat',
      benchmark: '5+ cái mỗi bên',
    ),
    _LevelOption(
      grade: LeverageGrade.d,
      exerciseId: 'nordic_hamstring_curl',
      title: 'Nordic Hamstring',
      benchmark: 'Cuộn lên không chống tay',
    ),
    _LevelOption(
      grade: LeverageGrade.dPlus,
      exerciseId: 'dragon_squat',
      title: 'Dragon Squat',
      benchmark: 'Luồn chân sâu kiểm soát',
    ),
  ],
};

/// Mở bảng chọn mốc thực lực 4 nhóm (`Đẩy · Kéo · Lõi · Chân`).
/// Khi lưu sẽ tự mở khóa các bậc tương ứng trong 12 cây kỹ năng và sinh buổi tập mới.
Future<void> showCalisthenicsLevelTestSheet(
  BuildContext context,
  WorkoutRepository workout,
) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (_) => CalisthenicsLevelTestSheet(workout: workout),
  );
}

class CalisthenicsLevelTestSheet extends StatefulWidget {
  const CalisthenicsLevelTestSheet({super.key, required this.workout});

  final WorkoutRepository workout;

  @override
  State<CalisthenicsLevelTestSheet> createState() =>
      _CalisthenicsLevelTestSheetState();
}

class _CalisthenicsLevelTestSheetState
    extends State<CalisthenicsLevelTestSheet> {
  late final Map<LeveragePillar, LeverageGrade> _selected;
  LeveragePillar _activePillar = LeveragePillar.push;
  bool _saved = false;

  @override
  void initState() {
    super.initState();
    final rec = widget.workout.calisthenicsRecords;
    _selected = {
      for (final pillar in LeveragePillar.values)
        pillar: _closestGrade(pillar, rec.effectiveGradeFor(pillar)),
    };
  }

  LeverageGrade _closestGrade(LeveragePillar pillar, LeverageGrade target) {
    final options = _pillarOptions[pillar]!;
    var best = options.first.grade;
    var bestDiff = (target.index - best.index).abs();
    for (final opt in options) {
      final diff = (target.index - opt.grade.index).abs();
      if (diff <= bestDiff) {
        best = opt.grade;
        bestDiff = diff;
      }
    }
    return best;
  }

  Future<void> _save() async {
    final user = AuthScope.maybeOf(context, listen: false)?.currentUser;
    HapticFeedback.mediumImpact();
    AudioService().playSuccess();
    await widget.workout.saveCalisthenicsLevelTest(user?.id ?? 'local', _selected);
    if (!mounted) return;
    setState(() => _saved = true);
  }

  @override
  Widget build(BuildContext context) {
    final surface = AppTheme.surfaceOf(context);
    final bg = AppTheme.backgroundOf(context);
    final textPrimary = AppTheme.textPrimaryOf(context);
    final textSecondary = AppTheme.textSecondaryOf(context);
    final avgIdx = (_selected.values.fold<int>(0, (s, g) => s + g.index) /
            _selected.length)
        .round()
        .clamp(0, LeverageGrade.values.length - 1);
    final overallGrade = LeverageGrade.values[avgIdx];

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.86,
      ),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: Column(
        children: [
          const SizedBox(height: 10),
          Container(
            width: 44,
            height: 4,
            decoration: BoxDecoration(
              color: textSecondary.withValues(alpha: 0.3),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 14, 6),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _saved ? 'Buổi tập theo mốc mới' : 'Chọn mốc kỹ năng',
                        style: TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                          color: textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _saved
                            ? 'Đã mở khóa cây kỹ năng tới mốc ${overallGrade.label}'
                            : 'Tự mở khóa bậc đã đạt & xếp buổi tập vừa sức.',
                        style: TextStyle(fontSize: 12.5, color: textSecondary),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: Icon(Icons.close_rounded, color: textSecondary),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
          ),
          if (!_saved)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
              child: Row(
                children: [
                  for (final p in LeveragePillar.values)
                    Expanded(
                      child: Padding(
                        padding: EdgeInsets.only(
                          right: p == LeveragePillar.legs ? 0 : 6,
                        ),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: () {
                            HapticFeedback.selectionClick();
                            setState(() => _activePillar = p);
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            decoration: BoxDecoration(
                              color: _activePillar == p
                                  ? HFColors.primary
                                  : bg,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Column(
                              children: [
                                Text(
                                  p.shortLabelVi,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w800,
                                    color: _activePillar == p
                                        ? Colors.white
                                        : textPrimary,
                                  ),
                                ),
                                Text(
                                  _selected[p]!.label,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    color: _activePillar == p
                                        ? Colors.white.withValues(alpha: 0.9)
                                        : Color(_selected[p]!.colorValue),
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
          const Divider(height: 1),
          Expanded(
            child: _saved
                ? _buildGeneratedWorkouts(context)
                : ListView(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                    children: [
                      for (final opt in _pillarOptions[_activePillar]!)
                        _buildOptionCard(opt, bg, textPrimary, textSecondary),
                    ],
                  ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
              child: Row(
                children: [
                  if (_saved) ...[
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => setState(() => _saved = false),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: HFColors.primaryOf(context),
                          side: BorderSide(
                            color: HFColors.primary.withValues(alpha: 0.4),
                          ),
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                        child: const Text(
                          'Đổi lại',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                    flex: 2,
                    child: ElevatedButton(
                      key: const ValueKey('save_level_test_btn'),
                      onPressed: _saved ? () => Navigator.pop(context) : _save,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: HFColors.primary,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      child: Text(
                        _saved ? 'Xong' : 'Áp dụng mốc (${overallGrade.label})',
                        style: const TextStyle(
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
        ],
      ),
    );
  }

  Widget _buildOptionCard(
    _LevelOption opt,
    Color bg,
    Color textPrimary,
    Color textSecondary,
  ) {
    final isSelected = _selected[_activePillar] == opt.grade;
    final img = ExerciseCatalogSource.instance.byId(opt.exerciseId)?.imageAsset ??
        resolveMovementImage(opt.exerciseId);
    final gradeColor = Color(opt.grade.colorValue);

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () {
          HapticFeedback.selectionClick();
          setState(() => _selected[_activePillar] = opt.grade);
        },
        child: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: isSelected
                ? HFColors.primary.withValues(alpha: 0.12)
                : bg,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isSelected ? HFColors.primary : Colors.transparent,
              width: 1.5,
            ),
          ),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.asset(
                  img,
                  width: 48,
                  height: 48,
                  cacheWidth: 140,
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
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 1.5,
                          ),
                          decoration: BoxDecoration(
                            color: gradeColor.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            opt.grade.label,
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w900,
                              color: gradeColor,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            opt.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                              color: textPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      opt.benchmark,
                      style: TextStyle(fontSize: 12, color: textSecondary),
                    ),
                  ],
                ),
              ),
              if (isSelected)
                const Icon(
                  Icons.check_circle_rounded,
                  size: 22,
                  color: HFColors.primary,
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildGeneratedWorkouts(BuildContext context) {
    final user = AuthScope.maybeOf(context, listen: false)?.currentUser;
    final plans = CalisthenicsCatalog.personalLevelWorkoutsFor(
      widget.workout.calisthenicsRecords,
    );
    final bg = AppTheme.backgroundOf(context);
    final textPrimary = AppTheme.textPrimaryOf(context);
    final textSecondary = AppTheme.textSecondaryOf(context);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
      children: [
        for (final preset in plans)
          Builder(
            builder: (context) {
              final w = preset.toWorkout(weightKg: user?.weightKg);
              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: bg,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Image.asset(
                        w.imageAsset ?? resolveMovementImage('pushups'),
                        width: 52,
                        height: 52,
                        cacheWidth: 140,
                        fit: BoxFit.cover,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            preset.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                              color: textPrimary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${preset.exercises.length} bài · ${w.durationMinutes} phút',
                            style: TextStyle(fontSize: 12, color: textSecondary),
                          ),
                        ],
                      ),
                    ),
                    ElevatedButton(
                      onPressed: () {
                        Navigator.pop(context);
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => ActiveWorkoutScreen(
                              repository: widget.workout,
                              workout: w,
                              exercises: preset.toExerciseMaps(),
                              initialRestSeconds: preset.restSeconds,
                            ),
                          ),
                        );
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: HFColors.primary,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 8,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: const Text(
                        'Tập',
                        style: TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
      ],
    );
  }
}
