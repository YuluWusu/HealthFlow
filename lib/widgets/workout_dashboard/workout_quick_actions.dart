import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../design_system/design_system.dart';
import '../../services/audio_service.dart';

/// Thanh 4 thao tác nhanh cho module Bài tập:
/// Bắt đầu tập (Emerald chính) · Kế hoạch tập · Lịch tập · Lịch sử.
class WorkoutQuickActionsRow extends StatelessWidget {
  const WorkoutQuickActionsRow({
    super.key,
    required this.onStartWorkout,
    required this.onOpenPlans,
    required this.onOpenSchedule,
    required this.onOpenHistory,
  });

  final VoidCallback onStartWorkout;
  final VoidCallback onOpenPlans;
  final VoidCallback onOpenSchedule;
  final VoidCallback onOpenHistory;

  @override
  Widget build(BuildContext context) {
    final isDark = HFColors.isDark(context);

    return Row(
      children: [
        Expanded(
          child: _QuickActionItem(
            label: 'Bắt đầu\ntập',
            icon: Icons.play_arrow_rounded,
            isPrimary: true,
            iconColor: Colors.white,
            bgColor: HFColors.primary,
            onTap: onStartWorkout,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _QuickActionItem(
            label: 'Kế hoạch\ntập',
            icon: Icons.event_note_rounded,
            iconColor: HFColors.primaryOf(context),
            bgColor: isDark ? HFColors.darkSurfaceElevated : HFColors.mint,
            onTap: onOpenPlans,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _QuickActionItem(
            label: 'Lịch\ntập',
            icon: Icons.calendar_month_rounded,
            iconColor: isDark ? HFColors.emeraldDarkAccent : HFColors.tealDeep,
            bgColor:
                isDark ? HFColors.darkSurfaceElevated : HFColors.activityTint,
            onTap: onOpenSchedule,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _QuickActionItem(
            label: 'Lịch sử\ntập',
            icon: Icons.history_rounded,
            iconColor: HFColors.calorie,
            bgColor:
                isDark ? HFColors.darkSurfaceElevated : HFColors.calorieTint,
            onTap: onOpenHistory,
          ),
        ),
      ],
    );
  }
}

class _QuickActionItem extends StatelessWidget {
  const _QuickActionItem({
    required this.label,
    required this.icon,
    required this.iconColor,
    required this.bgColor,
    required this.onTap,
    this.isPrimary = false,
  });

  final String label;
  final IconData icon;
  final Color iconColor;
  final Color bgColor;
  final VoidCallback onTap;
  final bool isPrimary;

  @override
  Widget build(BuildContext context) {
    final isDark = HFColors.isDark(context);
    final br = BorderRadius.circular(20);

    return HFPressScale(
      onTap: () {
        AudioService().playTap();
        HapticFeedback.selectionClick();
        onTap();
      },
      child: Container(
        constraints: const BoxConstraints(minHeight: 88),
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 9),
        decoration: BoxDecoration(
          borderRadius: br,
          gradient: isPrimary ? HFColors.emeraldButtonGradient : null,
          color: isPrimary ? null : HFColors.surfaceOf(context),
          border: isPrimary
              ? null
              : Border.all(color: HFColors.borderOf(context)),
          boxShadow: isPrimary
              ? HFShadows.glow(HFColors.primary, isDark: isDark, blur: 14)
              : HFShadows.soft(isDark: isDark),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isPrimary
                    ? Colors.white.withValues(alpha: 0.22)
                    : bgColor,
              ),
              child: Icon(icon, size: 19, color: iconColor),
            ),
            const SizedBox(height: 6),
            Text(
              label,
              maxLines: 2,
              textAlign: TextAlign.center,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: HFTypography.fontFamily,
                fontSize: 10.5,
                height: 1.15,
                fontWeight: FontWeight.w700,
                color: isPrimary ? Colors.white : HFColors.textPrimaryOf(context),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
