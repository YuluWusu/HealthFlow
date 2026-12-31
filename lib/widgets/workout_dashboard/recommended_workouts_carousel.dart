import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../data/calisthenics_catalog.dart';
import '../../data/workout_repository.dart';
import '../../design_system/design_system.dart';
import '../../models/user.dart';
import '../../models/workout.dart';
import '../../services/audio_service.dart';
import 'workout_category_strip.dart';

/// Danh sách ngang các bài tập đề xuất dựa hoàn toàn trên dữ liệu thật từ
/// `WorkoutRepository.catalog` & `CalisthenicsCatalog.basicWorkouts`.
///
/// Tuân thủ tuyệt đối quy tắc bảo toàn ảnh bài tập gốc: dùng đúng `imageAsset`
/// từ database/catalog, không thay thế hay tạo ảnh đè.
class RecommendedWorkoutsCarousel extends StatelessWidget {
  const RecommendedWorkoutsCarousel({
    super.key,
    required this.workout,
    required this.user,
    required this.category,
    required this.onOpenWorkout,
    required this.onQuickLog,
  });

  final WorkoutRepository workout;
  final User? user;
  final WorkoutFilterCategory category;
  final ValueChanged<Workout> onOpenWorkout;
  final VoidCallback onQuickLog;

  List<Workout> _buildFilteredList() {
    final personal = [
      for (final p in CalisthenicsCatalog.personalLevelWorkoutsFor(
        workout.calisthenicsRecords,
      ))
        p.toWorkout(weightKg: user?.weightKg),
    ];
    final all = <Workout>[
      ...personal,
      ...workout.catalog,
      for (final b in CalisthenicsCatalog.basicWorkouts)
        b.toWorkout(weightKg: user?.weightKg),
    ];

    if (category == WorkoutFilterCategory.all) {
      return all.take(10).toList();
    }

    final filtered = all.where((w) {
      final id = w.id.toLowerCase();
      final cat = w.category;
      switch (category) {
        case WorkoutFilterCategory.all:
          return true;
        case WorkoutFilterCategory.strength:
          return cat == 'Tăng cơ' ||
              cat == 'Sức bền' ||
              cat.contains('Pull') ||
              cat.contains('Push') ||
              cat == 'Ngực' ||
              cat == 'Bụng';
        case WorkoutFilterCategory.cardio:
          return id.contains('cardio') || cat == 'Tim mạch';
        case WorkoutFilterCategory.yoga:
          return id.contains('yoga');
        case WorkoutFilterCategory.stretch:
          return id.contains('gian-co');
        case WorkoutFilterCategory.hiit:
          return id.contains('hiit') ||
              (cat == 'Đốt mỡ' && w.intensity == WorkoutIntensity.intense);
        case WorkoutFilterCategory.relax:
          return cat == 'Thư giãn';
      }
    }).toList();

    return filtered.isNotEmpty ? filtered.take(10).toList() : all.take(8).toList();
  }

  String? _badgeFor(Workout item, int index) {
    if (workout.isCompletedToday(item.id)) return 'Đã tập hôm nay';
    if (item.id.startsWith('level-plan-')) return 'Theo mốc của bạn';
    final goal = (user?.healthGoal ?? '').toLowerCase();
    if (goal.contains('giảm') &&
        (item.category == 'Đốt mỡ' || item.category == 'Tim mạch')) {
      return 'Phù hợp với bạn';
    }
    if ((goal.contains('tăng cơ') || goal.contains('sức mạnh')) &&
        (item.category == 'Tăng cơ' ||
            item.category == 'Sức bền' ||
            item.category.contains('Pull') ||
            item.category.contains('Push'))) {
      return 'Phù hợp với bạn';
    }
    if (index == 0) return 'Đề xuất hôm nay';
    if ((item.met ?? 0) >= 7.5) return 'Đang phổ biến';
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final items = _buildFilteredList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                category == WorkoutFilterCategory.all
                    ? 'Đề xuất cho bạn'
                    : 'Đề xuất · ${category.label}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: HFTypography.heading(context).copyWith(fontSize: 16.5),
              ),
            ),
            TextButton.icon(
              onPressed: onQuickLog,
              style: TextButton.styleFrom(
                foregroundColor: HFColors.primaryOf(context),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              icon: const Icon(Icons.add_circle_outline_rounded, size: 17),
              label: const Text(
                'Ghi nhanh',
                style: TextStyle(
                  fontFamily: HFTypography.fontFamily,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 224,
          child: items.isEmpty
              ? const Row(
                  children: [
                    Expanded(child: HFSkeletonBox(height: 210, radius: 24)),
                    SizedBox(width: 12),
                    Expanded(child: HFSkeletonBox(height: 210, radius: 24)),
                  ],
                )
              : ListView.separated(
                  scrollDirection: Axis.horizontal,
                  physics: const BouncingScrollPhysics(),
                  itemCount: items.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 12),
                  itemBuilder: (context, index) {
                    final item = items[index];
                    final kcal = item.estimateCaloriesForWeight(user?.weightKg);
                    final badge = _badgeFor(item, index);
                    final isDone = workout.isCompletedToday(item.id);
                    return _RecommendedCard(
                      item: item,
                      kcal: kcal,
                      badge: badge,
                      isDone: isDone,
                      onTap: () {
                        AudioService().playTap();
                        HapticFeedback.selectionClick();
                        onOpenWorkout(item);
                      },
                    );
                  },
                ),
        ),
      ],
    );
  }
}

class _RecommendedCard extends StatelessWidget {
  const _RecommendedCard({
    required this.item,
    required this.kcal,
    required this.badge,
    required this.isDone,
    required this.onTap,
  });

  final Workout item;
  final int kcal;
  final String? badge;
  final bool isDone;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = HFColors.isDark(context);
    final imagePath = item.imageAsset ??
        resolveMuscleLevelImage(item.category, item.intensity);

    return HFPressScale(
      pressedScale: 0.97,
      onTap: onTap,
      child: Container(
        width: 234,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: HFColors.surfaceOf(context),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: HFColors.borderOf(context)),
          boxShadow: HFShadows.soft(isDark: isDark),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Ảnh bài tập gốc từ database/catalog (tỷ lệ đồng nhất)
            SizedBox(
              height: 112,
              width: double.infinity,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Image.asset(
                    imagePath,
                    fit: BoxFit.cover,
                    cacheWidth: 480,
                    errorBuilder: (_, _, _) => Container(
                      color: isDark
                          ? HFColors.darkSurfaceElevated
                          : HFColors.mint,
                      child: const Icon(
                        Icons.fitness_center_rounded,
                        color: HFColors.primary,
                        size: 32,
                      ),
                    ),
                  ),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Color(0x40000000), Colors.transparent],
                      ),
                    ),
                  ),
                  if (badge != null)
                    Positioned(
                      left: 10,
                      top: 10,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: isDone
                              ? HFColors.primary
                              : Colors.white.withValues(alpha: 0.92),
                          borderRadius: HFRadius.full,
                        ),
                        child: Text(
                          badge!,
                          style: TextStyle(
                            fontFamily: HFTypography.fontFamily,
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            color: isDone ? Colors.white : HFColors.deepEmerald,
                          ),
                        ),
                      ),
                    ),
                  Positioned(
                    right: 10,
                    top: 10,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.45),
                        borderRadius: HFRadius.full,
                      ),
                      child: Text(
                        item.intensity.label,
                        style: const TextStyle(
                          fontFamily: HFTypography.fontFamily,
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(13, 10, 11, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: HFTypography.subheading(context)
                          .copyWith(fontSize: 14.5),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      item.category,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: HFTypography.caption(context).copyWith(
                        fontSize: 11.5,
                        color: HFColors.primaryOf(context),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const Spacer(),
                    Row(
                      children: [
                        Icon(
                          Icons.schedule_rounded,
                          size: 13.5,
                          color: HFColors.textSecondaryOf(context),
                        ),
                        const SizedBox(width: 3),
                        Text(
                          '${item.durationMinutes}p',
                          style: HFTypography.caption(context).copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(width: 8),
                        const Icon(
                          Icons.local_fire_department_rounded,
                          size: 13.5,
                          color: HFColors.calorie,
                        ),
                        const SizedBox(width: 2),
                        Expanded(
                          child: Text(
                            '~$kcal kcal',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: HFTypography.caption(context).copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        Container(
                          width: 32,
                          height: 32,
                          decoration: const BoxDecoration(
                            gradient: HFColors.emeraldButtonGradient,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.play_arrow_rounded,
                            color: Colors.white,
                            size: 19,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
