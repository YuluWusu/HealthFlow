import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../design_system/design_system.dart';
import '../../services/audio_service.dart';

/// Khu vực nút chức năng nhanh hình tròn phong cách Orb Glassmorphism.
/// Bảo toàn đầy đủ các khóa test (`home_quick_weight_tile`,
/// `home_hero_heart_rate_card`, `home_hero_step_tracker_card`).
class QuickActionButtons extends StatelessWidget {
  const QuickActionButtons({
    super.key,
    required this.onNutrition,
    required this.onWorkout,
    required this.onBody,
    required this.onQuickWeight,
    required this.onHeartRate,
    required this.onSteps,
    required this.onCoach,
    required this.onBreathing,
  });

  final VoidCallback onNutrition;
  final VoidCallback onWorkout;
  final VoidCallback onBody;
  final VoidCallback? onQuickWeight;
  final VoidCallback onHeartRate;
  final VoidCallback onSteps;
  final VoidCallback onCoach;
  final VoidCallback onBreathing;

  @override
  Widget build(BuildContext context) {
    final row1 = [
      _OrbAction(
        label: 'Nhật ký\nDinh dưỡng',
        icon: HFIcons.mealJournal,
        colors: const [HFColors.emeraldBright, HFColors.primary],
        onTap: onNutrition,
      ),
      _OrbAction(
        label: 'Tập luyện',
        icon: HFIcons.activity,
        colors: const [HFColors.teal, HFColors.deepEmerald],
        onTap: onWorkout,
      ),
      _OrbAction(
        label: 'Theo dõi\nCơ thể',
        icon: HFIcons.hydration,
        colors: const [Color(0xFF38BDF8), HFColors.hydrationDeep],
        onTap: onBody,
      ),
      _OrbAction(
        orbKey: const ValueKey('home_quick_weight_tile'),
        label: 'Cân nhanh',
        icon: HFIcons.weight,
        colors: const [HFColors.calorieLight, HFColors.calorie],
        onTap: onQuickWeight ?? onBody,
      ),
    ];

    final row2 = [
      _OrbAction(
        orbKey: const ValueKey('home_hero_heart_rate_card'),
        label: 'Đo nhịp tim',
        icon: HFIcons.heartRate,
        colors: const [Color(0xFFFB7185), HFColors.heart],
        onTap: onHeartRate,
      ),
      _OrbAction(
        orbKey: const ValueKey('home_hero_step_tracker_card'),
        label: 'Đi bộ &\nBước chân',
        icon: HFIcons.steps,
        colors: const [Color(0xFF2DD4BF), HFColors.tealDeep],
        onTap: onSteps,
      ),
      _OrbAction(
        label: 'Trợ lý\nSức khỏe',
        icon: HFIcons.coach,
        colors: const [HFColors.emeraldDarkAccent, HFColors.primary],
        onTap: onCoach,
      ),
      _OrbAction(
        label: 'Thở &\nThư giãn',
        icon: HFIcons.relaxation,
        colors: const [Color(0xFFA78BFA), HFColors.relaxation],
        onTap: onBreathing,
      ),
    ];

    return HFGlassCard(
      radius: HFRadius.lg,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 14),
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final action in row1)
                Expanded(child: _CircularOrbButton(action: action)),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final action in row2)
                Expanded(child: _CircularOrbButton(action: action)),
            ],
          ),
        ],
      ),
    );
  }
}

class _OrbAction {
  const _OrbAction({
    this.orbKey,
    required this.label,
    required this.icon,
    required this.colors,
    required this.onTap,
  });

  final Key? orbKey;
  final String label;
  final IconData icon;
  final List<Color> colors;
  final VoidCallback onTap;
}

class _CircularOrbButton extends StatefulWidget {
  const _CircularOrbButton({required this.action});

  final _OrbAction action;

  @override
  State<_CircularOrbButton> createState() => _CircularOrbButtonState();
}

class _CircularOrbButtonState extends State<_CircularOrbButton> {
  bool _pressed = false;
  bool _hovered = false;

  void _trigger() {
    HapticFeedback.selectionClick();
    AudioService().playTap();
    widget.action.onTap();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = HFColors.isDark(context);
    final accent = widget.action.colors.last;
    final scale = _pressed ? 0.90 : (_hovered ? 1.06 : 1.0);

    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        key: widget.action.orbKey,
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => setState(() => _pressed = true),
        onTapUp: (_) => setState(() => _pressed = false),
        onTapCancel: () => setState(() => _pressed = false),
        onTap: _trigger,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedScale(
                scale: scale,
                duration: const Duration(milliseconds: 140),
                curve: Curves.easeOutCubic,
                child: Container(
                  width: 56,
                  height: 56,
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: accent.withValues(alpha: isDark ? 0.16 : 0.11),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: isDark ? 0.12 : 0.72),
                      width: 1.0,
                    ),
                  ),
                  child: Container(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: widget.action.colors,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: accent.withValues(alpha: isDark ? 0.35 : 0.42),
                          blurRadius: 12,
                          offset: const Offset(0, 5),
                        ),
                      ],
                    ),
                    child: Icon(
                      widget.action.icon,
                      color: Colors.white,
                      size: 22,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                widget.action.label,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 10.5,
                  height: 1.2,
                  fontWeight: FontWeight.w700,
                  color: HFColors.textPrimaryOf(context),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
