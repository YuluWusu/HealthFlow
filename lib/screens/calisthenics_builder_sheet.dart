import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/auth_scope.dart';
import '../data/calisthenics_catalog.dart';
import '../data/exercise_catalog_source.dart';
import '../data/workout_repository.dart';
import '../models/calisthenics_models.dart';
import '../models/workout.dart';
import '../services/audio_service.dart';
import '../theme/app_theme.dart';
import 'active_workout_screen.dart';
import 'calisthenics_timer_screen.dart';

/// Bảng tạo nhanh bài tập (hít đất, kéo xà, gập bụng, squat, giữ tĩnh) tông sáng tối giản.
Future<void> showCalisthenicsBuilderSheet(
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
    builder: (_) => _CalisthenicsBuilderSheet(repository: repository),
  );
}

class _CalisthenicsBuilderSheet extends StatefulWidget {
  const _CalisthenicsBuilderSheet({required this.repository});

  final WorkoutRepository repository;

  @override
  State<_CalisthenicsBuilderSheet> createState() =>
      _CalisthenicsBuilderSheetState();
}

class _CalisthenicsBuilderSheetState extends State<_CalisthenicsBuilderSheet> {
  final TextEditingController _nameCtrl = TextEditingController(
    text: 'Buổi tập tự chọn',
  );
  int _filterIndex = 0;
  int _restSeconds = 45;
  final List<ConfiguredExercise> _selected = [
    ConfiguredExercise(
      exerciseId: 'pushups',
      name: 'Hít đất cơ bản',
      reps: 'x20',
      imageAsset: resolveMovementImage('pushups'),
      muscleGroup: 'Ngực',
      met: 7.5,
    ),
    ConfiguredExercise(
      exerciseId: 'diamond_pushup',
      name: 'Hít đất Kim cương',
      reps: 'x15',
      imageAsset: resolveMovementImage('diamond_pushup'),
      muscleGroup: 'Cánh tay',
      met: 8.0,
    ),
  ];

  static const List<({String label, List<String> ids})> _filters = [
    (
      label: 'Đẩy (Push)',
      ids: [
        'pushups',
        'diamond_pushup',
        'wide_pushups',
        'archer_pushup',
        'pseudo_planche_pushup',
        'explosive_clap_pushup',
        'decline_pushup',
        'parallel_bar_dip',
        'straight_bar_dip',
        'korean_dip',
        'pike_pushups',
      ],
    ),
    (
      label: 'Kéo (Pull)',
      ids: [
        'strict_pullup',
        'chin_up',
        'wide_pullup',
        'commando_pullup',
        'australian_pullup',
        'archer_pullup',
        'explosive_chest_pullup',
        'bar_muscle_up',
      ],
    ),
    (
      label: 'Bụng (Core)',
      ids: [
        'abs_crunch',
        'leg_raises',
        'hanging_leg_raise',
        'windshield_wiper',
        'plank',
        'hollow_body_hold',
        'lsit_hold',
        'dragon_flag',
      ],
    ),
    (
      label: 'Chân (Legs)',
      ids: [
        'squat',
        'lunges',
        'bulgarian_split_squat',
        'jump_squats',
        'assisted_pistol_squat',
        'pistol_squat',
        'shrimp_squat',
      ],
    ),
    (
      label: 'Bổ trợ Skill',
      ids: [
        'frog_stand',
        'planche_lean_hold',
        'tuck_planche',
        'tuck_planche_pushup',
        'full_planche',
        'tuck_front_lever',
        'front_lever_raise',
        'tuck_front_lever_row',
        'full_front_lever',
        'skin_the_cat',
        'tuck_back_lever',
        'wall_handstand_hold',
        'freestanding_handstand',
        'handstand_pushup',
        'human_flag_hold',
      ],
    ),
  ];

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  List<ExerciseItem> _filteredPool() {
    final targetIds = _filters[_filterIndex].ids;
    final all = ExerciseCatalogSource.instance.all;
    final map = {for (final e in all) e.id: e};
    return [
      for (final id in targetIds)
        if (map.containsKey(id)) map[id]!,
    ];
  }

  void _applyTemplate(int index) {
    final t = CalisthenicsCatalog.signatureTemplates[index];
    HapticFeedback.selectionClick();
    AudioService().playTap();
    setState(() {
      _nameCtrl.text = t.title;
      _restSeconds = t.restSeconds;
      _selected
        ..clear()
        ..addAll(t.exercises);
    });
  }

  void _addMovement(ExerciseItem ex) {
    HapticFeedback.selectionClick();
    setState(() {
      _selected.add(
        ConfiguredExercise(
          exerciseId: ex.id,
          name: ex.name,
          reps: ex.defaultReps,
          imageAsset: ex.imageAsset,
          muscleGroup: ex.muscleGroup,
          met: ex.met,
        ),
      );
    });
  }

  void _cycleWeight(int idx) {
    const weights = <double>[0, 5, 10, 15, 20, 30];
    final cur = _selected[idx].addedWeightKg;
    final pos = weights.indexOf(cur);
    final next = weights[(pos + 1) % weights.length];
    HapticFeedback.selectionClick();
    setState(() => _selected[idx] = _selected[idx].copyWith(addedWeightKg: next));
  }

  void _launchInEmom() {
    if (_selected.isEmpty) return;
    final names = _selected.map((e) => e.displayNameWithWeight).join(' · ');
    final avgMet =
        _selected.fold<double>(0, (s, e) => s + e.met) / _selected.length;
    Navigator.of(context).pop();
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => CalisthenicsTimerScreen(
          repository: widget.repository,
          initialMode: CalisthenicsMode.emom,
          initialMovementName: names,
          met: avgMet,
        ),
      ),
    );
  }

  void _adjustTarget(int idx, int delta) {
    final item = _selected[idx];
    if (item.isTimeBased) {
      final parts = item.reps.split(':');
      final curSec = (int.tryParse(parts.first) ?? 0) * 60 +
          (int.tryParse(parts.length > 1 ? parts[1] : '20') ?? 20);
      final nextSec = (curSec + delta * 5).clamp(5, 300);
      final fmt =
          '${(nextSec ~/ 60).toString().padLeft(2, '0')}:${(nextSec % 60).toString().padLeft(2, '0')}';
      setState(() => _selected[idx] = item.copyWith(reps: fmt));
    } else {
      final match = RegExp(r'(\d+)').firstMatch(item.reps);
      final curReps = match != null ? (int.tryParse(match.group(1)!) ?? 12) : 12;
      final nextReps = (curReps + delta * 2).clamp(1, 200);
      setState(() => _selected[idx] = item.copyWith(reps: 'x$nextReps'));
    }
  }

  Future<void> _saveAndMaybeStart({required bool startImmediately}) async {
    if (_selected.isEmpty) return;
    final user = AuthScope.of(context, listen: false).currentUser;
    if (user == null) return;

    final saved = await widget.repository.saveCustomPlan(
      userId: user.id,
      name: _nameCtrl.text.trim().isEmpty
          ? 'Buổi tập tự chọn'
          : _nameCtrl.text.trim(),
      description: '',
      category: _selected.first.muscleGroup,
      intensity: WorkoutIntensity.moderate,
      restSeconds: _restSeconds,
      exercises: List<ConfiguredExercise>.from(_selected),
    );
    await AudioService().playSuccess();
    if (!mounted) return;

    final nav = Navigator.of(context);
    nav.pop();
    if (startImmediately) {
      nav.push(
        MaterialPageRoute<void>(
          builder: (_) => ActiveWorkoutScreen(
            repository: widget.repository,
            workout: saved.toWorkout(weightKg: user.weightKg),
            exercises: saved.toExerciseMaps(),
            initialRestSeconds: saved.restSeconds,
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final pool = _filteredPool();

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.88,
      minChildSize: 0.6,
      maxChildSize: 0.95,
      builder: (context, scrollCtrl) {
        return ListView(
          key: const ValueKey('cali_builder_scroll'),
          controller: scrollCtrl,
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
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
            const SizedBox(height: 14),
            Text(
              'Tạo bài tập nhanh',
              style: TextStyle(
                color: AppTheme.textPrimaryOf(context),
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 62,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: CalisthenicsCatalog.signatureTemplates.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (context, i) {
                  final tpl = CalisthenicsCatalog.signatureTemplates[i];
                  return GestureDetector(
                    onTap: () => _applyTemplate(i),
                    child: Container(
                      width: 175,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: AppTheme.lightGreen,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            tpl.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: AppTheme.primary,
                              fontWeight: FontWeight.bold,
                              fontSize: 12.5,
                            ),
                          ),
                          Text(
                            tpl.subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: AppTheme.textSecondaryOf(context),
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _nameCtrl,
              decoration: InputDecoration(
                labelText: 'Tên bài tập',
                filled: true,
                fillColor: AppTheme.backgroundOf(context),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Text(
                  'Nghỉ giữa bài:',
                  style: TextStyle(
                    color: AppTheme.textPrimaryOf(context),
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Expanded(
                  child: Slider(
                    value: _restSeconds.toDouble(),
                    min: 15,
                    max: 120,
                    divisions: 21,
                    activeColor: AppTheme.primary,
                    onChanged: (v) => setState(() => _restSeconds = v.round()),
                  ),
                ),
                Text(
                  '${_restSeconds}s',
                  style: const TextStyle(
                    color: AppTheme.primary,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            for (var i = 0; i < _selected.length; i++)
              Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: AppTheme.backgroundOf(context),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${i + 1}. ${_selected[i].name}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: AppTheme.textPrimaryOf(context),
                              fontWeight: FontWeight.w600,
                              fontSize: 13.5,
                            ),
                          ),
                        ),
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          onPressed: () => _adjustTarget(i, -1),
                          icon: const Icon(Icons.remove_circle_outline, size: 20),
                        ),
                        Text(
                          _selected[i].reps,
                          style: const TextStyle(
                            color: AppTheme.primary,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          onPressed: () => _adjustTarget(i, 1),
                          icon: const Icon(
                            Icons.add_circle_outline,
                            color: AppTheme.primary,
                            size: 20,
                          ),
                        ),
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          onPressed: () => setState(() => _selected.removeAt(i)),
                          icon: const Icon(
                            Icons.close_rounded,
                            color: Colors.black45,
                            size: 18,
                          ),
                        ),
                      ],
                    ),
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: GestureDetector(
                        onTap: () => _cycleWeight(i),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: _selected[i].addedWeightKg > 0
                                ? const Color(0xFFE0F2FE)
                                : Colors.white,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: _selected[i].addedWeightKg > 0
                                  ? const Color(0xFF0284C7)
                                  : Colors.black12,
                            ),
                          ),
                          child: Text(
                            _selected[i].addedWeightKg > 0
                                ? 'Street-Lifting +${_selected[i].addedWeightKg.round()}kg (bấm để đổi)'
                                : '+ Thêm tạ (0kg)',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: _selected[i].addedWeightKg > 0
                                  ? const Color(0xFF0369A1)
                                  : AppTheme.textSecondaryOf(context),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 12),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (var i = 0; i < _filters.length; i++)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(_filters[i].label),
                        selected: _filterIndex == i,
                        onSelected: (_) => setState(() => _filterIndex = i),
                        selectedColor: AppTheme.primary,
                        backgroundColor: AppTheme.backgroundOf(context),
                        checkmarkColor: Colors.white,
                        side: BorderSide.none,
                        labelStyle: TextStyle(
                          color: _filterIndex == i
                              ? Colors.white
                              : AppTheme.textPrimaryOf(context),
                          fontWeight: FontWeight.w600,
                          fontSize: 12.5,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final ex in pool)
                  ActionChip(
                    avatar: const Icon(
                      Icons.add_rounded,
                      size: 16,
                      color: AppTheme.primary,
                    ),
                    label: Text(ex.name),
                    backgroundColor: AppTheme.backgroundOf(context),
                    side: BorderSide.none,
                    labelStyle: TextStyle(
                      color: AppTheme.textPrimaryOf(context),
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                    ),
                    onPressed: () => _addMovement(ex),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            if (_selected.isNotEmpty)
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: _launchInEmom,
                  icon: const Icon(Icons.av_timer_rounded, size: 17),
                  label: const Text('Chạy kiểu đồng hồ EMOM'),
                  style: TextButton.styleFrom(
                    foregroundColor: const Color(0xFF0284C7),
                    visualDensity: VisualDensity.compact,
                  ),
                ),
              ),
            const SizedBox(height: 4),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: _selected.isEmpty
                        ? null
                        : () => _saveAndMaybeStart(startImmediately: false),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppTheme.primary,
                      side: const BorderSide(color: AppTheme.primary),
                      minimumSize: const Size.fromHeight(48),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: const Text(
                      'Lưu lộ trình',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ElevatedButton.icon(
                    key: const ValueKey('cali_builder_save_and_start_btn'),
                    onPressed: _selected.isEmpty
                        ? null
                        : () => _saveAndMaybeStart(startImmediately: true),
                    icon: const Icon(Icons.play_arrow_rounded),
                    label: const Text(
                      'Tập ngay',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.primary,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      minimumSize: const Size.fromHeight(48),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}
