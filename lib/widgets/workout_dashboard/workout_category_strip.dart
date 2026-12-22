import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../design_system/design_system.dart';
import '../../services/audio_service.dart';

/// Danh mục lọc bài tập dạng biểu tượng tròn nền pastel có thể cuộn ngang.
enum WorkoutFilterCategory {
  all('Tất cả', Icons.apps_rounded, [Color(0xFF16865B), Color(0xFF38A995)], Color(0xFFDDF5E9)),
  strength('Sức mạnh', Icons.fitness_center_rounded, [Color(0xFF075A40), Color(0xFF16865B)], Color(0xFFE6F7EF)),
  cardio('Cardio', Icons.directions_run_rounded, [Color(0xFF38BDF8), Color(0xFF0284C7)], Color(0xFFE6F4FE)),
  yoga('Yoga', Icons.self_improvement_rounded, [Color(0xFF9B83E8), Color(0xFF7C3AED)], Color(0xFFF1ECFA)),
  stretch('Giãn cơ', Icons.accessibility_new_rounded, [Color(0xFF2DD4BF), Color(0xFF0D9488)], Color(0xFFE3F6F2)),
  hiit('HIIT', Icons.local_fire_department_rounded, [Color(0xFFF2AA55), Color(0xFFEA580C)], Color(0xFFFFF3E6)),
  relax('Thư giãn', Icons.spa_rounded, [Color(0xFF34D399), Color(0xFF059669)], Color(0xFFEFF9F3));

  const WorkoutFilterCategory(
    this.label,
    this.icon,
    this.gradientColors,
    this.pastelBg,
  );

  final String label;
  final IconData icon;
  final List<Color> gradientColors;
  final Color pastelBg;
}

class WorkoutCategoryStrip extends StatelessWidget {
  const WorkoutCategoryStrip({
    super.key,
    required this.selected,
    required this.onSelected,
  });

  final WorkoutFilterCategory selected;
  final ValueChanged<WorkoutFilterCategory> onSelected;

  @override
  Widget build(BuildContext context) {
    final isDark = HFColors.isDark(context);
    final categories = WorkoutFilterCategory.values;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Danh mục',
          style: HFTypography.heading(context).copyWith(fontSize: 16.5),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 88,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            itemCount: categories.length,
            separatorBuilder: (_, _) => const SizedBox(width: 12),
            itemBuilder: (context, index) {
              final cat = categories[index];
              final active = cat == selected;
              final accent = cat.gradientColors.first;

              return HFPressScale(
                pressedScale: 0.93,
                onTap: () {
                  AudioService().playTap();
                  HapticFeedback.selectionClick();
                  onSelected(cat);
                },
                child: SizedBox(
                  width: 62,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AnimatedContainer(
                        duration: HFMotion.of(context, HFMotion.fast),
                        curve: HFMotion.standard,
                        width: 56,
                        height: 56,
                        padding: const EdgeInsets.all(3),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: active
                                ? HFColors.primaryOf(context)
                                : Colors.transparent,
                            width: 2,
                          ),
                          boxShadow: active
                              ? HFShadows.glow(
                                  HFColors.primary,
                                  isDark: isDark,
                                  blur: 12,
                                )
                              : null,
                        ),
                        child: Container(
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: active
                                ? LinearGradient(
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                    colors: cat.gradientColors,
                                  )
                                : null,
                            color: active
                                ? null
                                : (isDark
                                    ? accent.withValues(alpha: 0.16)
                                    : cat.pastelBg),
                          ),
                          child: Icon(
                            cat.icon,
                            size: 24,
                            color: active ? Colors.white : accent,
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        cat.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontFamily: HFTypography.fontFamily,
                          fontSize: 11.5,
                          fontWeight:
                              active ? FontWeight.w800 : FontWeight.w600,
                          color: active
                              ? HFColors.primaryOf(context)
                              : HFColors.textPrimaryOf(context),
                        ),
                      ),
                    ],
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
