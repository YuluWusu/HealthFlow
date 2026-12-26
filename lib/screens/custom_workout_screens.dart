import 'dart:async';

import 'package:flutter/material.dart';

import '../data/app_scope.dart';
import '../data/auth_scope.dart';
import '../data/exercise_catalog_source.dart';
import '../data/workout_repository.dart';
import '../design_system/design_system.dart';
import '../models/workout.dart';
import '../services/audio_service.dart';
import '../theme/app_theme.dart';
import '../widgets/adaptive_layout.dart';
import 'active_workout_screen.dart';
import 'exercise_detail_sheet.dart';

/// Mở danh sách chương trình tập tùy chỉnh của người dùng (lưu bền vững SQLite).
Future<void> openCustomWorkoutListScreen(BuildContext context) {
  return Navigator.push<void>(
    context,
    MaterialPageRoute(builder: (_) => const CustomWorkoutListScreen()),
  );
}

/// Mở từ điển 52+ động tác chuẩn kèm tra cứu trực tuyến WGER.
Future<void> showExerciseEncyclopediaSheet(
  BuildContext context,
  WorkoutRepository repository,
) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: AppTheme.surfaceOf(context),
    builder: (_) => _AddExerciseSheet(
      repository: repository,
      browseOnly: true,
    ),
  );
}

// ═══════════════════════════════════════════════════════════════════════════════
//  1. DANH SÁCH CHƯƠNG TRÌNH TẬP TÙY CHỈNH (SQLite + Cloud Sync)
// ═══════════════════════════════════════════════════════════════════════════════

class CustomWorkoutListScreen extends StatelessWidget {
  const CustomWorkoutListScreen({super.key});

  Future<void> _createNew(
    BuildContext context,
    WorkoutRepository repo,
    String userId,
  ) async {
    final draft = await Navigator.push<_CustomPlanDraft>(
      context,
      MaterialPageRoute(
        builder: (_) => EditCustomWorkoutScreen(repository: repo),
      ),
    );
    if (draft == null) return;
    await repo.saveCustomPlan(
      userId: userId,
      name: draft.name,
      description: draft.description,
      category: draft.category,
      intensity: draft.intensity,
      restSeconds: draft.restSeconds,
      exercises: draft.exercises,
    );
    await AudioService().playSuccess();
  }

  Future<void> _deletePlanWithUndo(
    BuildContext context,
    WorkoutRepository repo,
    String userId,
    CustomWorkoutPlan plan,
  ) async {
    final removed = await repo.deleteCustomPlan(userId, plan.id);
    if (removed == null || !context.mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          content: Text('Đã xóa chương trình "${removed.name}"'),
          action: SnackBarAction(
            label: 'Hoàn tác',
            textColor: Colors.amberAccent,
            onPressed: () => repo.restoreCustomPlan(removed),
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final auth = AuthScope.of(context);
    final user = auth.currentUser;

    return Scaffold(
      backgroundColor: AppTheme.backgroundOf(context),
      appBar: AppBar(
        backgroundColor: AppTheme.surfaceOf(context),
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        leading: IconButton(
          icon: Icon(
            Icons.arrow_back_rounded,
            color: AppTheme.textPrimaryOf(context),
          ),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'CHƯƠNG TRÌNH TỰ TẠO',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: AppTheme.textPrimaryOf(context),
            letterSpacing: 0.4,
          ),
        ),
      ),
      floatingActionButton: user == null
          ? null
          : FloatingActionButton.extended(
              backgroundColor: AppTheme.primary,
              foregroundColor: Colors.white,
              onPressed: () => _createNew(context, app.workout, user.id),
              icon: const Icon(Icons.add_rounded),
              label: const Text(
                'Tạo chương trình',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
      body: ListenableBuilder(
        listenable: app.workout,
        builder: (context, _) {
          final plans = app.workout.customPlans;
          if (plans.isEmpty) {
            return Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 68,
                      height: 68,
                      decoration: BoxDecoration(
                        color: AppTheme.primary.withValues(alpha: 0.12),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.fitness_center_rounded,
                        color: AppTheme.primary,
                        size: 32,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'Chưa có chương trình tự tạo nào',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.textPrimaryOf(context),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Tự kết hợp các động tác yêu thích, chỉnh số hiệp và thời gian nghỉ theo thể lực của riêng bạn.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13,
                        color: AppTheme.textSecondaryOf(context),
                      ),
                    ),
                  ],
                ),
              ),
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 90),
            itemCount: plans.length,
            itemBuilder: (context, index) {
              final plan = plans[index];
              final kcal = plan.estimateCalories(weightKg: user?.weightKg);
              return Container(
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: AppTheme.softShadow(opacity: 0.04),
                ),
                child: Material(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  clipBehavior: Clip.antiAlias,
                  child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => CustomWorkoutDetailScreen(
                          repository: app.workout,
                          planId: plan.id,
                        ),
                      ),
                    );
                  },
                  leading: Container(
                    width: 50,
                    height: 50,
                    decoration: BoxDecoration(
                      color: AppTheme.primary.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Icon(
                      Icons.bolt_rounded,
                      color: AppTheme.primary,
                      size: 26,
                    ),
                  ),
                  title: Text(
                    plan.name,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 15.5,
                    ),
                  ),
                  subtitle: Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      '${plan.estimatedMinutes} phút · ${plan.exercises.length} bài tập · ~$kcal kcal · Nghỉ ${plan.restSeconds}s',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppTheme.textSecondaryOf(context),
                      ),
                    ),
                  ),
                  trailing: user == null
                      ? const Icon(Icons.chevron_right_rounded)
                      : IconButton(
                          tooltip: 'Xóa chương trình',
                          icon: Icon(
                            Icons.delete_outline_rounded,
                            color: AppTheme.textSecondaryOf(context),
                          ),
                          onPressed: () => _deletePlanWithUndo(
                            context,
                            app.workout,
                            user.id,
                            plan,
                          ),
                        ),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
//  2. CHI TIẾT CHƯƠNG TRÌNH TỰ TẠO
// ═══════════════════════════════════════════════════════════════════════════════

class CustomWorkoutDetailScreen extends StatelessWidget {
  const CustomWorkoutDetailScreen({
    super.key,
    required this.repository,
    required this.planId,
  });

  final WorkoutRepository repository;
  final String planId;

  Future<void> _rename(
    BuildContext context,
    CustomWorkoutPlan plan,
    String userId,
  ) async {
    final ctrl = TextEditingController(text: plan.name);
    final newName = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        title: const Text('Đổi tên chương trình'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: const InputDecoration(hintText: 'Nhập tên mới'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(
              'Hủy',
              style: TextStyle(color: AppTheme.textSecondaryOf(context)),
            ),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.primary,
              foregroundColor: Colors.white,
            ),
            child: const Text('Lưu'),
          ),
        ],
      ),
    );
    if (newName != null && newName.isNotEmpty) {
      await repository.saveCustomPlan(
        userId: userId,
        id: plan.id,
        name: newName,
        description: plan.description,
        category: plan.category,
        intensity: plan.intensity,
        restSeconds: plan.restSeconds,
        exercises: plan.exercises,
      );
    }
  }

  Future<void> _edit(
    BuildContext context,
    CustomWorkoutPlan plan,
    String userId,
  ) async {
    final draft = await Navigator.push<_CustomPlanDraft>(
      context,
      MaterialPageRoute(
        builder: (_) => EditCustomWorkoutScreen(
          repository: repository,
          initialPlan: plan,
        ),
      ),
    );
    if (draft == null) return;
    await repository.saveCustomPlan(
      userId: userId,
      id: plan.id,
      name: draft.name,
      description: draft.description,
      category: draft.category,
      intensity: draft.intensity,
      restSeconds: draft.restSeconds,
      exercises: draft.exercises,
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = AuthScope.of(context).currentUser;

    return ListenableBuilder(
      listenable: repository,
      builder: (context, _) {
        final plan =
            repository.customPlans.where((p) => p.id == planId).firstOrNull;
        if (plan == null) {
          return Scaffold(
            backgroundColor: AppTheme.surfaceOf(context),
            appBar: AppBar(backgroundColor: AppTheme.surfaceOf(context)),
            body: const Center(child: Text('Chương trình không còn tồn tại.')),
          );
        }

        final kcal = plan.estimateCalories(weightKg: user?.weightKg);

        return Scaffold(
          backgroundColor: AppTheme.surfaceOf(context),
          appBar: AppBar(
            backgroundColor: AppTheme.surfaceOf(context),
            elevation: 0,
            surfaceTintColor: Colors.transparent,
            leading: IconButton(
              icon: Icon(
                Icons.arrow_back_rounded,
                color: AppTheme.textPrimaryOf(context),
              ),
              onPressed: () => Navigator.pop(context),
            ),
            actions: [
              if (user != null)
                PopupMenuButton<String>(
                  color: AppTheme.surfaceOf(context),
                  icon: Icon(
                    Icons.more_vert,
                    color: AppTheme.textPrimaryOf(context),
                  ),
                  onSelected: (value) async {
                    if (value == 'rename') {
                      await _rename(context, plan, user.id);
                    } else if (value == 'edit') {
                      await _edit(context, plan, user.id);
                    } else if (value == 'duplicate') {
                      await repository.saveCustomPlan(
                        userId: user.id,
                        name: '${plan.name} (Bản sao)',
                        description: plan.description,
                        category: plan.category,
                        intensity: plan.intensity,
                        restSeconds: plan.restSeconds,
                        exercises: plan.exercises,
                      );
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Đã nhân bản chương trình tập.'),
                          ),
                        );
                      }
                    } else if (value == 'delete') {
                      await repository.deleteCustomPlan(user.id, plan.id);
                      if (context.mounted) Navigator.pop(context);
                    }
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(
                      value: 'rename',
                      child: Row(
                        children: [
                          Icon(Icons.drive_file_rename_outline, size: 20),
                          SizedBox(width: 10),
                          Text('Đổi tên'),
                        ],
                      ),
                    ),
                    PopupMenuItem(
                      value: 'edit',
                      child: Row(
                        children: [
                          Icon(Icons.edit_outlined, size: 20),
                          SizedBox(width: 10),
                          Text('Chỉnh sửa bài tập'),
                        ],
                      ),
                    ),
                    PopupMenuItem(
                      value: 'duplicate',
                      child: Row(
                        children: [
                          Icon(Icons.copy_rounded, size: 20),
                          SizedBox(width: 10),
                          Text('Nhân bản'),
                        ],
                      ),
                    ),
                    PopupMenuItem(
                      value: 'delete',
                      child: Row(
                        children: [
                          Icon(
                            Icons.delete_outline,
                            size: 20,
                            color: Colors.redAccent,
                          ),
                          SizedBox(width: 10),
                          Text(
                            'Xóa chương trình',
                            style: TextStyle(color: Colors.redAccent),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
            ],
          ),
          body: SafeArea(
            child: AdaptiveLayout.isLandscape(context)
                ? AdaptiveTwoPane(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                    leftFlex: 5,
                    rightFlex: 6,
                    gap: 22,
                    left: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                plan.name,
                                style: TextStyle(
                                  fontSize: 22,
                                  fontWeight: FontWeight.bold,
                                  color: AppTheme.textPrimaryOf(context),
                                ),
                              ),
                            ),
                            if (user != null)
                              IconButton(
                                tooltip: 'Chỉnh sửa chương trình',
                                onPressed: () => _edit(context, plan, user.id),
                                icon: const Icon(
                                  Icons.tune_rounded,
                                  color: AppTheme.primary,
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 14,
                          runSpacing: 6,
                          children: [
                            _infoInline(
                              Icons.schedule_rounded,
                              '${plan.estimatedMinutes} phút',
                            ),
                            _infoInline(
                              Icons.fitness_center_rounded,
                              '${plan.exercises.length} bài tập',
                            ),
                            _infoInline(
                              Icons.local_fire_department_rounded,
                              '~$kcal kcal',
                            ),
                            _infoInline(
                              Icons.hourglass_bottom_rounded,
                              'Nghỉ ${plan.restSeconds}s',
                            ),
                          ],
                        ),
                        const SizedBox(height: 18),
                        SizedBox(
                          width: double.infinity,
                          height: 48,
                          child: ElevatedButton.icon(
                            onPressed: plan.exercises.isEmpty
                                ? null
                                : () {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) => ActiveWorkoutScreen(
                                          repository: repository,
                                          workout: plan.toWorkout(
                                            weightKg: user?.weightKg,
                                          ),
                                          exercises: plan.toExerciseMaps(),
                                          initialRestSeconds: plan.restSeconds,
                                        ),
                                      ),
                                    );
                                  },
                            icon: const Icon(Icons.play_arrow_rounded),
                            label: const Text(
                              'Bắt đầu tập ngay',
                              style: TextStyle(
                                fontSize: 15.5,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppTheme.primary,
                              foregroundColor: Colors.white,
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(30),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    right: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Danh sách động tác (chạm để xem hướng dẫn)',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 8),
                        for (var index = 0;
                            index < plan.exercises.length;
                            index++)
                          _buildPlanExerciseItem(
                            context,
                            plan.exercises[index],
                            index,
                            user?.weightKg,
                          ),
                      ],
                    ),
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 24,
                          vertical: 6,
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                plan.name,
                                style: TextStyle(
                                  fontSize: 25,
                                  fontWeight: FontWeight.bold,
                                  color: AppTheme.textPrimaryOf(context),
                                ),
                              ),
                            ),
                            if (user != null)
                              IconButton(
                                tooltip: 'Chỉnh sửa chương trình',
                                onPressed: () => _edit(context, plan, user.id),
                                icon: const Icon(
                                  Icons.tune_rounded,
                                  color: AppTheme.primary,
                                ),
                              ),
                          ],
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 24),
                        child: Wrap(
                          spacing: 14,
                          runSpacing: 6,
                          children: [
                            _infoInline(
                              Icons.schedule_rounded,
                              '${plan.estimatedMinutes} phút',
                            ),
                            _infoInline(
                              Icons.fitness_center_rounded,
                              '${plan.exercises.length} bài tập',
                            ),
                            _infoInline(
                              Icons.local_fire_department_rounded,
                              '~$kcal kcal',
                            ),
                            _infoInline(
                              Icons.hourglass_bottom_rounded,
                              'Nghỉ ${plan.restSeconds}s',
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 24),
                        child: SizedBox(
                          width: double.infinity,
                          height: 52,
                          child: ElevatedButton.icon(
                            onPressed: plan.exercises.isEmpty
                                ? null
                                : () {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) => ActiveWorkoutScreen(
                                          repository: repository,
                                          workout: plan.toWorkout(
                                            weightKg: user?.weightKg,
                                          ),
                                          exercises: plan.toExerciseMaps(),
                                          initialRestSeconds: plan.restSeconds,
                                        ),
                                      ),
                                    );
                                  },
                            icon: const Icon(Icons.play_arrow_rounded),
                            label: const Text(
                              'Bắt đầu tập ngay',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppTheme.primary,
                              foregroundColor: Colors.white,
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(30),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 24),
                      const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 24),
                        child: Text(
                          'Danh sách động tác (chạm để xem hướng dẫn)',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Expanded(
                        child: ListView.builder(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 6,
                          ),
                          itemCount: plan.exercises.length,
                          itemBuilder: (context, index) =>
                              _buildPlanExerciseItem(
                            context,
                            plan.exercises[index],
                            index,
                            user?.weightKg,
                          ),
                        ),
                      ),
                    ],
                  ),
          ),
        );
      },
    );
  }

  Widget _buildPlanExerciseItem(
    BuildContext context,
    ConfiguredExercise ex,
    int index,
    double? userWeightKg,
  ) {
    return InkWell(
      onTap: () => showExerciseDetailByMap(
        context,
        ex.toExerciseMap(),
        userWeightKg: userWeightKg,
      ),
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
        child: Row(
          children: [
            Text(
              '${index + 1}'.padLeft(2, '0'),
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: AppTheme.textSecondaryOf(context),
              ),
            ),
            const SizedBox(width: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Image.asset(
                ex.imageAsset,
                width: 58,
                height: 58,
                cacheWidth: 160,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => Container(
                  width: 58,
                  height: 58,
                  color: AppTheme.lightGreen,
                  child: const Icon(
                    Icons.fitness_center_rounded,
                    color: AppTheme.primary,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    ex.name,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '${ex.reps} · ${ex.muscleGroup}',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: AppTheme.textSecondaryOf(context),
                    ),
                  ),
                ],
              ),
            ),
            const Icon(
              Icons.info_outline_rounded,
              size: 20,
              color: AppTheme.primary,
            ),
          ],
        ),
      ),
    );
  }

  Widget _infoInline(IconData icon, String text) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 15, color: AppTheme.textSecondary),
        const SizedBox(width: 4),
        Text(
          text,
          style: TextStyle(
            fontSize: 13,
            color: AppTheme.textSecondary,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
//  3. MÀN HÌNH SOẠN THẢO / CHỈNH SỬA CHƯƠNG TRÌNH TẬP
// ═══════════════════════════════════════════════════════════════════════════════

class _CustomPlanDraft {
  final String name;
  final String description;
  final String category;
  final WorkoutIntensity intensity;
  final int restSeconds;
  final List<ConfiguredExercise> exercises;

  const _CustomPlanDraft({
    required this.name,
    required this.description,
    required this.category,
    required this.intensity,
    required this.restSeconds,
    required this.exercises,
  });
}

/// Mở màn hình nhân bản / chỉnh sửa từ một bài tập mẫu rồi lưu thành chương trình riêng.
Future<CustomWorkoutPlan?> clonePresetToCustomPlan(
  BuildContext context, {
  required WorkoutRepository repository,
  required String userId,
  required String presetName,
  required String category,
  required WorkoutIntensity intensity,
  required List<ConfiguredExercise> initialExercises,
}) async {
  final seedPlan = CustomWorkoutPlan(
    id: 'draft',
    userId: userId,
    name: '$presetName (Tùy chỉnh)',
    category: category,
    intensity: intensity,
    restSeconds: repository.goalSettings.defaultRestSeconds,
    exercises: initialExercises,
    createdAt: DateTime.now(),
  );
  final draft = await Navigator.push<_CustomPlanDraft>(
    context,
    MaterialPageRoute(
      builder: (_) => EditCustomWorkoutScreen(
        repository: repository,
        initialPlan: seedPlan,
      ),
    ),
  );
  if (draft == null) return null;
  return repository.saveCustomPlan(
    userId: userId,
    name: draft.name,
    description: draft.description,
    category: draft.category,
    intensity: draft.intensity,
    restSeconds: draft.restSeconds,
    exercises: draft.exercises,
  );
}

class EditCustomWorkoutScreen extends StatefulWidget {
  const EditCustomWorkoutScreen({
    super.key,
    required this.repository,
    this.initialPlan,
  });

  final WorkoutRepository repository;
  final CustomWorkoutPlan? initialPlan;

  @override
  State<EditCustomWorkoutScreen> createState() =>
      _EditCustomWorkoutScreenState();
}

class _EditCustomWorkoutScreenState extends State<EditCustomWorkoutScreen> {
  late final TextEditingController _nameController;
  late WorkoutIntensity _intensity;
  late int _restSeconds;
  late final List<ConfiguredExercise> _exercises;

  @override
  void initState() {
    super.initState();
    final init = widget.initialPlan;
    _nameController = TextEditingController(
      text: init?.name ?? 'Chương trình mới',
    );
    _intensity = init?.intensity ?? WorkoutIntensity.moderate;
    _restSeconds =
        init?.restSeconds ?? widget.repository.goalSettings.defaultRestSeconds;
    _exercises = [
      if (init != null) ...init.exercises,
    ];
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _addExercises() async {
    final added = await showModalBottomSheet<List<ExerciseItem>>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppTheme.surfaceOf(context),
      builder: (_) => _AddExerciseSheet(repository: widget.repository),
    );
    if (added != null && added.isNotEmpty) {
      setState(() {
        for (final item in added) {
          _exercises.add(
            ConfiguredExercise(
              exerciseId:
                  '${item.id}_${DateTime.now().microsecondsSinceEpoch % 100000}',
              name: item.name,
              reps: item.defaultReps,
              imageAsset: item.imageAsset,
              muscleGroup: item.muscleGroup,
              met: item.met,
            ),
          );
        }
      });
    }
  }

  void _adjustAmount(int index, int delta) {
    setState(() {
      final ex = _exercises[index];
      final current = ex.reps;
      final timeParts = current.split(':');
      if (timeParts.length == 2) {
        final m = int.tryParse(timeParts[0]) ?? 0;
        final s = int.tryParse(timeParts[1]) ?? 30;
        final total = (m * 60 + s + delta * 5).clamp(10, 1800);
        final nextReps =
            '${(total ~/ 60).toString().padLeft(2, '0')}:${(total % 60).toString().padLeft(2, '0')}';
        _exercises[index] = ex.copyWith(reps: nextReps);
        return;
      }
      final match = RegExp(r'x(\d+)').firstMatch(current);
      if (match != null) {
        final count = int.parse(match.group(1)!);
        final updated = (count + delta).clamp(1, 300);
        final nextReps = current.replaceRange(
          match.start,
          match.end,
          'x$updated',
        );
        _exercises[index] = ex.copyWith(reps: nextReps);
      }
    });
  }

  void _save() {
    if (_exercises.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Hãy thêm ít nhất 1 động tác vào chương trình.'),
        ),
      );
      return;
    }
    final dominantMuscle = _exercises.first.muscleGroup;
    Navigator.pop(
      context,
      _CustomPlanDraft(
        name: _nameController.text.trim().isEmpty
            ? 'Chương trình tự tạo'
            : _nameController.text.trim(),
        description: '',
        category: dominantMuscle,
        intensity: _intensity,
        restSeconds: _restSeconds,
        exercises: List.unmodifiable(_exercises),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = AuthScope.of(context, listen: false).currentUser;
    final previewPlan = CustomWorkoutPlan(
      id: 'preview',
      userId: user?.id ?? '',
      name: _nameController.text,
      intensity: _intensity,
      restSeconds: _restSeconds,
      exercises: _exercises,
      createdAt: DateTime.now(),
    );
    final estMins = _exercises.isEmpty ? 0 : previewPlan.estimatedMinutes;
    final estKcal = _exercises.isEmpty
        ? 0
        : previewPlan.estimateCalories(weightKg: user?.weightKg);

    final isLandscape = AdaptiveLayout.isLandscape(context);

    Widget exercisesArea() {
      if (_exercises.isEmpty) {
        return Center(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: TextButton.icon(
              onPressed: _addExercises,
              icon: const Icon(Icons.add_rounded, size: 22),
              label: const Text(
                'Chọn bài tập từ thư viện',
                textAlign: TextAlign.center,
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ),
        );
      }
      return ReorderableListView.builder(
        padding: const EdgeInsets.symmetric(horizontal: 18),
        itemCount: _exercises.length,
        buildDefaultDragHandles: false,
        onReorder: (oldIndex, newIndex) {
          setState(() {
            if (newIndex > oldIndex) newIndex -= 1;
            final item = _exercises.removeAt(oldIndex);
            _exercises.insert(newIndex, item);
          });
        },
        itemBuilder: (context, index) {
          final ex = _exercises[index];
          return Container(
            key: ValueKey(ex.exerciseId),
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppTheme.backgroundOf(context).withValues(alpha: 0.6),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                ReorderableDragStartListener(
                  index: index,
                  child: Icon(
                    Icons.drag_handle_rounded,
                    color: AppTheme.textSecondaryOf(context),
                  ),
                ),
                const SizedBox(width: 10),
                GestureDetector(
                  onTap: () => showExerciseDetailByMap(
                    context,
                    ex.toExerciseMap(),
                    userWeightKg: user?.weightKg,
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: Image.asset(
                      ex.imageAsset,
                      width: 54,
                      height: 54,
                      cacheWidth: 160,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => Container(
                        width: 54,
                        height: 54,
                        color: AppTheme.lightGreen,
                        child: const Icon(
                          Icons.fitness_center_rounded,
                          color: AppTheme.primary,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        ex.name,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          _roundStepBtn(
                            Icons.remove,
                            () => _adjustAmount(index, -1),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            ex.reps,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: AppTheme.primary,
                            ),
                          ),
                          const SizedBox(width: 8),
                          _roundStepBtn(
                            Icons.add,
                            () => _adjustAmount(index, 1),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Xóa khỏi chương trình',
                  icon: Icon(
                    Icons.close_rounded,
                    size: 20,
                    color: AppTheme.textSecondaryOf(context),
                  ),
                  onPressed: () => setState(() => _exercises.removeAt(index)),
                ),
              ],
            ),
          );
        },
      );
    }

    Widget saveBtn() {
      return SizedBox(
        width: double.infinity,
        height: 50,
        child: ElevatedButton(
          onPressed: _save,
          style: ElevatedButton.styleFrom(
            backgroundColor: AppTheme.primary,
            foregroundColor: Colors.white,
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(30),
            ),
          ),
          child: const Text(
            'Lưu chương trình vào SQLite',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: AppTheme.surfaceOf(context),
      appBar: AppBar(
        backgroundColor: AppTheme.surfaceOf(context),
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        leading: IconButton(
          icon: Icon(
            Icons.arrow_back_rounded,
            color: AppTheme.textPrimaryOf(context),
          ),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'THIẾT KẾ CHƯƠNG TRÌNH',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: AppTheme.textPrimaryOf(context),
          ),
        ),
      ),
      body: SafeArea(
        child: isLandscape
            ? Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    flex: 5,
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(20, 8, 12, 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          TextField(
                            controller: _nameController,
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: AppTheme.textPrimaryOf(context),
                            ),
                            decoration: InputDecoration(
                              labelText: 'Tên chương trình tập',
                              filled: true,
                              fillColor: AppTheme.backgroundOf(context),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(16),
                                borderSide: BorderSide.none,
                              ),
                              suffixIcon:
                                  const Icon(Icons.edit_outlined, size: 18),
                            ),
                          ),
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              for (final level in WorkoutIntensity.values)
                                ChoiceChip(
                                  label: Text(level.label),
                                  selected: _intensity == level,
                                  selectedColor:
                                      AppTheme.primary.withValues(alpha: 0.16),
                                  labelStyle: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                    color: _intensity == level
                                        ? AppTheme.primary
                                        : AppTheme.textSecondaryOf(context),
                                  ),
                                  onSelected: (_) =>
                                      setState(() => _intensity = level),
                                ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Text(
                                'Nghỉ giữa hiệp:',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: AppTheme.textSecondaryOf(context),
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(width: 8),
                              DropdownButton<int>(
                                value: [15, 25, 30, 45, 60]
                                        .contains(_restSeconds)
                                    ? _restSeconds
                                    : 30,
                                underline: const SizedBox.shrink(),
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.bold,
                                  color: AppTheme.primary,
                                ),
                                items: const [15, 25, 30, 45, 60]
                                    .map(
                                      (s) => DropdownMenuItem(
                                        value: s,
                                        child: Text('Nghỉ ${s}s'),
                                      ),
                                    )
                                    .toList(),
                                onChanged: (v) {
                                  if (v != null) {
                                    setState(() => _restSeconds = v);
                                  }
                                },
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  '${_exercises.length} bài · ~$estMins phút · ~$estKcal kcal',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.bold,
                                    color: AppTheme.textPrimaryOf(context),
                                  ),
                                ),
                              ),
                              TextButton.icon(
                                onPressed: _addExercises,
                                icon: const Icon(
                                  Icons.add_circle_outline,
                                  size: 18,
                                ),
                                label: const Text('Thêm bài'),
                                style: TextButton.styleFrom(
                                  foregroundColor: AppTheme.primary,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          saveBtn(),
                        ],
                      ),
                    ),
                  ),
                  const VerticalDivider(width: 1),
                  Expanded(
                    flex: 6,
                    child: Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: exercisesArea(),
                    ),
                  ),
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 6),
                    child: TextField(
                      controller: _nameController,
                      style: TextStyle(
                        fontSize: 21,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.textPrimaryOf(context),
                      ),
                      decoration: InputDecoration(
                        labelText: 'Tên chương trình tập',
                        filled: true,
                        fillColor: AppTheme.backgroundOf(context),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: BorderSide.none,
                        ),
                        suffixIcon: const Icon(Icons.edit_outlined, size: 18),
                      ),
                    ),
                  ),

                  // Tùy chọn cường độ & thời gian nghỉ
                  Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
                    child: Row(
                      children: [
                        Expanded(
                          child: Wrap(
                            spacing: 6,
                            children: [
                              for (final level in WorkoutIntensity.values)
                                ChoiceChip(
                                  label: Text(level.label),
                                  selected: _intensity == level,
                                  selectedColor:
                                      AppTheme.primary.withValues(alpha: 0.16),
                                  labelStyle: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                    color: _intensity == level
                                        ? AppTheme.primary
                                        : AppTheme.textSecondaryOf(context),
                                  ),
                                  onSelected: (_) =>
                                      setState(() => _intensity = level),
                                ),
                            ],
                          ),
                        ),
                        DropdownButton<int>(
                          value: [15, 25, 30, 45, 60].contains(_restSeconds)
                              ? _restSeconds
                              : 30,
                          underline: const SizedBox.shrink(),
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.primary,
                          ),
                          items: const [15, 25, 30, 45, 60]
                              .map(
                                (s) => DropdownMenuItem(
                                  value: s,
                                  child: Text('Nghỉ ${s}s'),
                                ),
                              )
                              .toList(),
                          onChanged: (v) {
                            if (v != null) setState(() => _restSeconds = v);
                          },
                        ),
                      ],
                    ),
                  ),

                  Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Động tác (${_exercises.length}) · ~$estMins phút · ~$estKcal kcal',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.bold,
                              color: AppTheme.textPrimaryOf(context),
                            ),
                          ),
                        ),
                        TextButton.icon(
                          onPressed: _addExercises,
                          icon: const Icon(Icons.add_circle_outline, size: 18),
                          label: const Text('Thêm bài'),
                          style: TextButton.styleFrom(
                            foregroundColor: AppTheme.primary,
                          ),
                        ),
                      ],
                    ),
                  ),

                  Expanded(child: exercisesArea()),

                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                    child: saveBtn(),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _roundStepBtn(IconData icon, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        width: 28,
        height: 28,
        decoration: BoxDecoration(
          color: AppTheme.surfaceOf(context),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: Colors.black12),
        ),
        child: Icon(icon, size: 15, color: AppTheme.textPrimaryOf(context)),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
//  4. KHO TỪ ĐIỂN BÀI TẬP + TÌM KIẾM KHÔNG DẤU + TRA CỨU TRỰC TUYẾN WGER API
// ═══════════════════════════════════════════════════════════════════════════════

class _AddExerciseSheet extends StatefulWidget {
  const _AddExerciseSheet({
    required this.repository,
    this.browseOnly = false,
  });

  final WorkoutRepository repository;
  final bool browseOnly;

  @override
  State<_AddExerciseSheet> createState() => _AddExerciseSheetState();
}

class _AddExerciseSheetState extends State<_AddExerciseSheet> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _selectedMuscle = 'Tất cả';
  WorkoutIntensity? _selectedDifficulty;

  final List<ExerciseItem> _selected = [];
  List<ExerciseItem> _onlineResults = const [];
  bool _loadingOnline = false;
  String? _onlineNotice;
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    _searchCtrl.dispose();
    super.dispose();
  }

  void _onQueryChanged(String value) {
    setState(() {
      _onlineNotice = null;
      if (value.trim().length < 2) {
        _onlineResults = const [];
        _loadingOnline = false;
      }
    });

    _debounce?.cancel();
    final q = value.trim();
    if (q.length < 2) return;

    _debounce = Timer(const Duration(milliseconds: 450), () async {
      if (!mounted) return;
      setState(() => _loadingOnline = true);
      try {
        final res = await widget.repository.searchOnlineExercises(q);
        if (!mounted || _searchCtrl.text.trim() != q) return;
        setState(() {
          _onlineResults = res;
          _loadingOnline = false;
        });
      } on ExerciseApiException catch (e) {
        if (!mounted || _searchCtrl.text.trim() != q) return;
        setState(() {
          _onlineResults = const [];
          _loadingOnline = false;
          _onlineNotice = e.message;
        });
      }
    });
  }

  void _toggleSelect(ExerciseItem item) {
    setState(() {
      final idx = _selected.indexWhere((e) => e.id == item.id);
      if (idx >= 0) {
        _selected.removeAt(idx);
      } else {
        _selected.add(item);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final user = AuthScope.of(context, listen: false).currentUser;
    final localItems = widget.repository.searchExercises(
      keyword: _searchCtrl.text,
      muscleGroup: _selectedMuscle,
      difficulty: _selectedDifficulty,
    );
    final groups = ['Tất cả', ...ExerciseCatalogSource.muscleGroups];
    final isLandscape = AdaptiveLayout.isLandscape(context);

    Widget searchBox() {
      return TextField(
        controller: _searchCtrl,
        onChanged: _onQueryChanged,
        decoration: InputDecoration(
          prefixIcon:
              const Icon(Icons.search_rounded, color: AppTheme.primary),
          suffixIcon: _searchCtrl.text.isEmpty
              ? null
              : IconButton(
                  icon: const Icon(Icons.clear_rounded, size: 18),
                  onPressed: () {
                    _searchCtrl.clear();
                    _onQueryChanged('');
                  },
                ),
          hintText: 'Tìm không dấu (VD: gap bung, squat, plank...)',
          hintStyle: const TextStyle(fontSize: 13),
          filled: true,
          fillColor: AppTheme.backgroundOf(context),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(24),
            borderSide: BorderSide.none,
          ),
          contentPadding: const EdgeInsets.symmetric(vertical: 0),
        ),
      );
    }

    Widget confirmButton() {
      return SizedBox(
        width: double.infinity,
        height: 48,
        child: ElevatedButton(
          onPressed: () => Navigator.pop(context, _selected),
          style: ElevatedButton.styleFrom(
            backgroundColor: AppTheme.primary,
            foregroundColor: Colors.white,
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(30),
            ),
          ),
          child: Text(
            _selected.isEmpty
                ? 'Đóng'
                : 'Thêm ${_selected.length} bài tập đã chọn',
            style: const TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      );
    }

    Widget resultsList({double bottomPad = 90}) {
      return ListView(
        padding: EdgeInsets.fromLTRB(18, 8, 18, bottomPad),
        children: [
          Text(
            'Bài tập gợi ý',
            style: const TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.bold,
              color: AppTheme.primary,
            ),
          ),
          const SizedBox(height: 10),
          if (localItems.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Text(
                'Không có bài tập phù hợp trong thư viện cơ bản. Đang tìm thêm...',
                style: TextStyle(
                  fontSize: 13,
                  color: HFColors.textSecondaryOf(context),
                ),
              ),
            )
          else
            for (final ex in localItems) _buildExerciseRow(ex, user?.weightKg),

          if (_loadingOnline) ...[
            const SizedBox(height: 14),
            Row(
              children: [
                const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Đang tìm thêm động tác mở rộng...',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: HFColors.textSecondaryOf(context),
                    ),
                  ),
                ),
              ],
            ),
          ],

          if (_onlineNotice != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: HFColors.elevatedSurfaceOf(context),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: HFColors.borderOf(context)),
              ),
              child: Text(
                _onlineNotice!,
                style: TextStyle(
                  fontSize: 12,
                  color: HFColors.textSecondaryOf(context),
                ),
              ),
            ),
          ],

          if (_onlineResults.isNotEmpty) ...[
            const SizedBox(height: 18),
            const Text(
              'Bài tập mở rộng',
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.bold,
                color: AppTheme.blue,
              ),
            ),
            const SizedBox(height: 10),
            for (final ex in _onlineResults)
              _buildExerciseRow(ex, user?.weightKg),
          ],
        ],
      );
    }

    final isDark = HFColors.isDark(context);
    final elevated = HFColors.elevatedSurfaceOf(context);
    final textPrimary = HFColors.textPrimaryOf(context);
    final textSecondary = HFColors.textSecondaryOf(context);
    final border = HFColors.borderOf(context);

    return Scaffold(
      backgroundColor: isDark ? HFColors.darkBackground : Colors.white,
      appBar: AppBar(
        backgroundColor: isDark ? HFColors.darkBackground : Colors.white,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        automaticallyImplyLeading: false,
        title: Text(
          widget.browseOnly
              ? 'Thư viện động tác'
              : 'Chọn bài tập thêm vào lộ trình',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: textPrimary,
          ),
        ),
        actions: [
          IconButton(
            icon: Icon(Icons.close_rounded, color: textPrimary),
            onPressed: () => Navigator.pop(context),
          ),
        ],
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      floatingActionButton: (widget.browseOnly || isLandscape)
          ? null
          : Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: confirmButton(),
            ),
      body: isLandscape
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  width: 276,
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(18, 4, 14, 18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        searchBox(),
                        const SizedBox(height: 12),
                        Text(
                          'Nhóm cơ',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.bold,
                            color: textSecondary,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            for (final g in groups)
                              ChoiceChip(
                                label: Text(g),
                                selected: g == _selectedMuscle,
                                selectedColor: AppTheme.primary,
                                backgroundColor: elevated,
                                side: BorderSide(
                                  color: g == _selectedMuscle
                                      ? AppTheme.primary
                                      : border,
                                ),
                                labelStyle: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: g == _selectedMuscle
                                      ? Colors.white
                                      : textPrimary,
                                ),
                                onSelected: (_) =>
                                    setState(() => _selectedMuscle = g),
                              ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Độ khó',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.bold,
                            color: textSecondary,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            for (final diff in [
                              null,
                              ...WorkoutIntensity.values,
                            ])
                              ChoiceChip(
                                label: Text(diff?.label ?? 'Tất cả'),
                                selected: _selectedDifficulty == diff,
                                selectedColor: AppTheme.primary
                                    .withValues(alpha: isDark ? 0.30 : 0.15),
                                backgroundColor: elevated,
                                side: BorderSide(
                                  color: _selectedDifficulty == diff
                                      ? HFColors.primaryOf(context)
                                      : border,
                                ),
                                labelStyle: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.bold,
                                  color: _selectedDifficulty == diff
                                      ? HFColors.primaryOf(context)
                                      : textSecondary,
                                ),
                                onSelected: (_) =>
                                    setState(() => _selectedDifficulty = diff),
                              ),
                          ],
                        ),
                        if (!widget.browseOnly) ...[
                          const SizedBox(height: 16),
                          confirmButton(),
                        ],
                      ],
                    ),
                  ),
                ),
                const VerticalDivider(width: 1),
                Expanded(child: resultsList(bottomPad: 20)),
              ],
            )
          : Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 4, 18, 8),
                  child: searchBox(),
                ),
                SizedBox(
                  height: 38,
                  child: ListView.separated(
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                    scrollDirection: Axis.horizontal,
                    itemCount: groups.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 8),
                    itemBuilder: (_, idx) {
                      final g = groups[idx];
                      final sel = g == _selectedMuscle;
                      return ChoiceChip(
                        label: Text(g),
                        selected: sel,
                        selectedColor: AppTheme.primary,
                        backgroundColor: elevated,
                        side: BorderSide(
                          color: sel ? AppTheme.primary : border,
                        ),
                        labelStyle: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: sel ? Colors.white : textPrimary,
                        ),
                        onSelected: (_) => setState(() => _selectedMuscle = g),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 6),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  child: Row(
                    children: [
                      Text(
                        'Độ khó:',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: textSecondary,
                        ),
                      ),
                      const SizedBox(width: 8),
                      for (final diff in [null, ...WorkoutIntensity.values])
                        Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: ChoiceChip(
                            label: Text(diff?.label ?? 'Tất cả'),
                            selected: _selectedDifficulty == diff,
                            selectedColor: AppTheme.primary
                                .withValues(alpha: isDark ? 0.30 : 0.15),
                            backgroundColor: elevated,
                            side: BorderSide(
                              color: _selectedDifficulty == diff
                                  ? HFColors.primaryOf(context)
                                  : border,
                            ),
                            labelStyle: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.bold,
                              color: _selectedDifficulty == diff
                                  ? HFColors.primaryOf(context)
                                  : textSecondary,
                            ),
                            onSelected: (_) =>
                                setState(() => _selectedDifficulty = diff),
                          ),
                        ),
                    ],
                  ),
                ),
                Expanded(
                  child: resultsList(bottomPad: widget.browseOnly ? 24 : 90),
                ),
              ],
            ),
    );
  }

  Widget _buildExerciseRow(ExerciseItem ex, double? weightKg) {
    final isDark = HFColors.isDark(context);
    final surface = HFColors.surfaceOf(context);
    final textPrimary = HFColors.textPrimaryOf(context);
    final textSecondary = HFColors.textSecondaryOf(context);
    final border = HFColors.borderOf(context);
    final isSelected = _selected.any((item) => item.id == ex.id);
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: isSelected
            ? AppTheme.primary.withValues(alpha: isDark ? 0.22 : 0.08)
            : surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isSelected ? HFColors.primaryOf(context) : border,
          width: isSelected ? 1.5 : 1,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () {
          if (widget.browseOnly) {
            showExerciseDetailSheet(
              context,
              exercise: ex,
              userWeightKg: weightKg,
            );
          } else {
            _toggleSelect(ex);
          }
        },
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Image.asset(
                  ex.imageAsset,
                  width: 54,
                  height: 54,
                  cacheWidth: 160,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => Container(
                    width: 54,
                    height: 54,
                    color: isDark
                        ? HFColors.primary.withValues(alpha: 0.20)
                        : AppTheme.lightGreen,
                    child: Icon(
                      Icons.fitness_center_rounded,
                      color: HFColors.primaryOf(context),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      ex.name,
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14.5,
                        color: textPrimary,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${ex.muscleGroup} · ${ex.defaultReps} · ${ex.difficulty.label}',
                      style: TextStyle(
                        fontSize: 12,
                        color: textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Xem kỹ thuật',
                icon: Icon(
                  Icons.info_outline_rounded,
                  size: 20,
                  color: HFColors.primaryOf(context),
                ),
                onPressed: () => showExerciseDetailSheet(
                  context,
                  exercise: ex,
                  userWeightKg: weightKg,
                ),
              ),
              if (widget.browseOnly)
                IconButton(
                  tooltip: 'Tập nhanh động tác này',
                  icon: Icon(
                    Icons.play_circle_fill_rounded,
                    color: HFColors.primaryOf(context),
                    size: 28,
                  ),
                  onPressed: () {
                    Navigator.pop(context);
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => ActiveWorkoutScreen(
                          repository: widget.repository,
                          workout: Workout(
                            id: 'single-${ex.id}',
                            name: ex.name,
                            durationMinutes: 3,
                            caloriesBurned: 25,
                            intensity: ex.difficulty,
                            category: ex.muscleGroup,
                            met: ex.met,
                            exerciseCount: 1,
                          ),
                          exercises: [ex.toExerciseMap()],
                        ),
                      ),
                    );
                  },
                )
              else
                Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    color: isSelected ? AppTheme.primary : surface,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: isSelected
                          ? AppTheme.primary
                          : textSecondary.withValues(alpha: 0.45),
                    ),
                  ),
                  child: isSelected
                      ? const Icon(Icons.check, color: Colors.white, size: 15)
                      : null,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
