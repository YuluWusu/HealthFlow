import 'package:flutter/material.dart';

import '../data/calisthenics_catalog.dart';
import '../data/workout_repository.dart';
import '../models/calisthenics_models.dart';
import '../screens/calisthenics_builder_sheet.dart';
import '../screens/calisthenics_skill_screen.dart';
import '../screens/calisthenics_timer_screen.dart';
import '../screens/custom_workout_screens.dart';
import '../services/audio_service.dart';
import '../theme/app_theme.dart';

/// Thanh bấm giờ nhanh 5 chế độ (EMOM, Tabata, AMRAP, Giữ tĩnh, Tháp Reps)
/// thiết kế sáng, ít chữ, thân thiện người dùng.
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
    const visuals = <CalisthenicsMode, (IconData, Color)>{
      CalisthenicsMode.emom: (Icons.av_timer_rounded, AppTheme.primary),
      CalisthenicsMode.tabata: (
        Icons.local_fire_department_rounded,
        AppTheme.orange
      ),
      CalisthenicsMode.amrap: (Icons.loop_rounded, AppTheme.blue),
      CalisthenicsMode.staticHold: (
        Icons.self_improvement_rounded,
        AppTheme.purple
      ),
      CalisthenicsMode.pyramid: (
        Icons.signal_cellular_alt_rounded,
        Color(0xFF0D9488)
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
          height: 82,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: CalisthenicsMode.values.length,
            separatorBuilder: (_, _) => const SizedBox(width: 10),
            itemBuilder: (context, index) {
              final mode = CalisthenicsMode.values[index];
              final (icon, color) = visuals[mode]!;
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
                    width: 122,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: color.withValues(alpha: 0.18),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(icon, color: color, size: 20),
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

/// Danh sách thẻ Kỹ năng (dùng ngay bên trong bộ lọc "Nhóm cơ & Kỹ năng" thống nhất).
class UnifiedSkillCardsList extends StatelessWidget {
  const UnifiedSkillCardsList({
    super.key,
    required this.workout,
  });

  final WorkoutRepository workout;

  @override
  Widget build(BuildContext context) {
    final records = workout.calisthenicsRecords;
    return Column(
      children: [
        for (final tree in CalisthenicsCatalog.skillTrees)
          Builder(
            builder: (context) {
              final accent = Color(tree.accentColorValue);
              final unlocked = records.unlockedCountForTree(tree);
              final total = tree.steps.length;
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
                    boxShadow: AppTheme.softShadow(opacity: 0.04),
                  ),
                  child: Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(14),
                        child: Image.asset(
                          tree.imageAsset,
                          width: 64,
                          height: 64,
                          fit: BoxFit.cover,
                        ),
                      ),
                      const SizedBox(width: 14),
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
                                Text(
                                  '$unlocked/$total bước',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                    color: accent,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 3),
                            Text(
                              '${tree.vietnameseTitle} · ${tree.focusTag}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppTheme.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 8),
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
                      const SizedBox(width: 8),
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

/// Khối Bài tập tự tạo gộp gọn 2 trong 1 (Tạo nhanh hít đất/xà + Danh sách đã lưu).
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
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: AppTheme.lightGreen,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.tune_rounded,
                  color: AppTheme.primary,
                  size: 21,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Bài tập tự tạo',
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    Text(
                      count > 0
                          ? 'Đã lưu $count bài tập riêng'
                          : 'Tự ghép hít đất, kéo xà, gập bụng, squat',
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
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.primary,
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
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppTheme.primary,
                    side: BorderSide(
                      color: AppTheme.primary.withValues(alpha: 0.35),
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
