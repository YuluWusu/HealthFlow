import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show HapticFeedback;

import '../tokens/hf_animations.dart';
import '../tokens/hf_colors.dart';
import '../tokens/hf_spacing.dart';
import '../tokens/hf_typography.dart';

/// Hệ thống 6 loại nút dùng chung cho HealthFlow:
/// 1. [HFPrimaryButton]
/// 2. [HFSecondaryButton]
/// 3. [HFIconButton]
/// 4. [HFCircularActionButton]
/// 5. [HFFloatingActionButton]
/// 6. [HFSegmentedControl]
///
/// Tất cả hỗ trợ trạng thái: Default · Hover · Pressed · Disabled · Loading.

/// 1. Nút hành động chính (Gradient Emerald, bo tròn hiện đại).
class HFPrimaryButton extends StatefulWidget {
  const HFPrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.isLoading = false,
    this.expand = false,
    this.gradient = HFColors.emeraldButtonGradient,
    this.height = 48,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool isLoading;
  final bool expand;
  final Gradient gradient;
  final double height;

  @override
  State<HFPrimaryButton> createState() => _HFPrimaryButtonState();
}

class _HFPrimaryButtonState extends State<HFPrimaryButton> {
  bool _hovered = false;

  bool get _enabled => widget.onPressed != null && !widget.isLoading;

  @override
  Widget build(BuildContext context) {
    final isDark = HFColors.isDark(context);
    final br = HFRadius.medium;

    final button = MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: HFPressScale(
        enabled: _enabled,
        onTap: _enabled
            ? () {
                HapticFeedback.selectionClick();
                widget.onPressed?.call();
              }
            : null,
        child: AnimatedOpacity(
          opacity: _enabled ? 1.0 : 0.52,
          duration: HFMotion.of(context, HFMotion.instant),
          child: AnimatedContainer(
            duration: HFMotion.of(context, HFMotion.fast),
            height: widget.height,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            decoration: BoxDecoration(
              gradient: widget.gradient,
              borderRadius: br,
              boxShadow: _enabled
                  ? HFShadows.glow(
                      HFColors.primary,
                      isDark: isDark,
                      blur: _hovered ? 22 : 14,
                    )
                  : null,
            ),
            child: Row(
              mainAxisSize: widget.expand ? MainAxisSize.max : MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (widget.isLoading)
                  const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.2,
                      color: Colors.white,
                    ),
                  )
                else ...[
                  if (widget.icon != null) ...[
                    Icon(widget.icon, size: 19, color: Colors.white),
                    const SizedBox(width: 8),
                  ],
                  Flexible(
                    child: Text(
                      widget.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: HFTypography.bodyMedium(context, color: Colors.white)
                          .copyWith(fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );

    return widget.expand ? SizedBox(width: double.infinity, child: button) : button;
  }
}

/// 2. Nút hành động phụ (Soft Mint / Glass outline).
class HFSecondaryButton extends StatefulWidget {
  const HFSecondaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.isLoading = false,
    this.expand = false,
    this.accentColor = HFColors.primary,
    this.height = 46,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool isLoading;
  final bool expand;
  final Color accentColor;
  final double height;

  @override
  State<HFSecondaryButton> createState() => _HFSecondaryButtonState();
}

class _HFSecondaryButtonState extends State<HFSecondaryButton> {
  bool _hovered = false;

  bool get _enabled => widget.onPressed != null && !widget.isLoading;

  @override
  Widget build(BuildContext context) {
    final isDark = HFColors.isDark(context);
    final fg = isDark ? HFColors.emeraldDarkAccent : widget.accentColor;

    final button = MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: HFPressScale(
        enabled: _enabled,
        onTap: _enabled
            ? () {
                HapticFeedback.selectionClick();
                widget.onPressed?.call();
              }
            : null,
        child: AnimatedOpacity(
          opacity: _enabled ? 1.0 : 0.5,
          duration: HFMotion.of(context, HFMotion.instant),
          child: AnimatedContainer(
            duration: HFMotion.of(context, HFMotion.fast),
            height: widget.height,
            padding: const EdgeInsets.symmetric(horizontal: 18),
            decoration: BoxDecoration(
              color: isDark
                  ? widget.accentColor.withValues(alpha: _hovered ? 0.22 : 0.14)
                  : (_hovered ? HFColors.mint : HFColors.softMint),
              borderRadius: HFRadius.medium,
              border: Border.all(
                color: fg.withValues(alpha: _hovered ? 0.45 : 0.24),
                width: 1.1,
              ),
            ),
            child: Row(
              mainAxisSize: widget.expand ? MainAxisSize.max : MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (widget.isLoading)
                  SizedBox(
                    width: 17,
                    height: 17,
                    child: CircularProgressIndicator(strokeWidth: 2, color: fg),
                  )
                else ...[
                  if (widget.icon != null) ...[
                    Icon(widget.icon, size: 18, color: fg),
                    const SizedBox(width: 7),
                  ],
                  Flexible(
                    child: Text(
                      widget.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: HFTypography.bodyMedium(context, color: fg)
                          .copyWith(fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );

    return widget.expand ? SizedBox(width: double.infinity, child: button) : button;
  }
}

/// 3. Nút Icon bo tròn dạng kính mờ dùng cho AppBar & Toolbar.
class HFIconButton extends StatefulWidget {
  const HFIconButton({
    super.key,
    required this.icon,
    required this.onPressed,
    this.tooltip,
    this.color,
    this.backgroundColor,
    this.size = 40,
    this.iconSize = 20,
    this.isLoading = false,
  });

  final IconData icon;
  final VoidCallback? onPressed;
  final String? tooltip;
  final Color? color;
  final Color? backgroundColor;
  final double size;
  final double iconSize;
  final bool isLoading;

  @override
  State<HFIconButton> createState() => _HFIconButtonState();
}

class _HFIconButtonState extends State<HFIconButton> {
  bool _hovered = false;

  bool get _enabled => widget.onPressed != null && !widget.isLoading;

  @override
  Widget build(BuildContext context) {
    final isDark = HFColors.isDark(context);
    final bg = widget.backgroundColor ??
        (isDark
            ? Colors.white.withValues(alpha: _hovered ? 0.14 : 0.08)
            : Colors.white.withValues(alpha: _hovered ? 0.96 : 0.84));
    final fg = widget.color ?? HFColors.textPrimaryOf(context);

    final child = MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: HFPressScale(
        enabled: _enabled,
        onTap: widget.onPressed,
        child: AnimatedOpacity(
          opacity: _enabled ? 1 : 0.45,
          duration: HFMotion.of(context, HFMotion.instant),
          child: Container(
            width: widget.size,
            height: widget.size,
            decoration: BoxDecoration(
              color: bg,
              shape: BoxShape.circle,
              border: Border.all(color: HFColors.glassBorderOf(context), width: 1),
              boxShadow: HFShadows.soft(isDark: isDark),
            ),
            child: Center(
              child: widget.isLoading
                  ? SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2, color: fg),
                    )
                  : Icon(widget.icon, size: widget.iconSize, color: fg),
            ),
          ),
        ),
      ),
    );

    if (widget.tooltip != null) {
      return Tooltip(message: widget.tooltip!, child: child);
    }
    return child;
  }
}

/// 4. Nút chức năng hình tròn phát sáng (Orb Quick Action Button).
class HFCircularActionButton extends StatefulWidget {
  const HFCircularActionButton({
    super.key,
    required this.icon,
    required this.label,
    required this.gradientColors,
    required this.onTap,
    this.orbSize = 54,
    this.badgeText,
    this.enabled = true,
  });

  final IconData icon;
  final String label;
  final List<Color> gradientColors;
  final VoidCallback? onTap;
  final double orbSize;
  final String? badgeText;
  final bool enabled;

  @override
  State<HFCircularActionButton> createState() => _HFCircularActionButtonState();
}

class _HFCircularActionButtonState extends State<HFCircularActionButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final isDark = HFColors.isDark(context);
    final primaryColor = widget.gradientColors.first;
    final canTap = widget.enabled && widget.onTap != null;

    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: HFPressScale(
        enabled: canTap,
        pressedScale: 0.93,
        onTap: canTap
            ? () {
                HapticFeedback.selectionClick();
                widget.onTap?.call();
              }
            : null,
        child: AnimatedOpacity(
          opacity: canTap ? 1.0 : 0.48,
          duration: HFMotion.of(context, HFMotion.instant),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.center,
                children: [
                  AnimatedContainer(
                    duration: HFMotion.of(context, HFMotion.fast),
                    width: widget.orbSize + 10,
                    height: widget.orbSize + 10,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: primaryColor.withValues(
                        alpha: _hovered
                            ? (isDark ? 0.24 : 0.18)
                            : (isDark ? 0.14 : 0.10),
                      ),
                    ),
                  ),
                  AnimatedContainer(
                    duration: HFMotion.of(context, HFMotion.fast),
                    width: widget.orbSize,
                    height: widget.orbSize,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: widget.gradientColors,
                      ),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.55),
                        width: 1.5,
                      ),
                      boxShadow: HFShadows.glow(
                        primaryColor,
                        isDark: isDark,
                        blur: _hovered ? 20 : 14,
                      ),
                    ),
                    child: Icon(widget.icon, color: Colors.white, size: widget.orbSize * 0.44),
                  ),
                  if (widget.badgeText != null)
                    Positioned(
                      right: -2,
                      top: -2,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                        decoration: BoxDecoration(
                          color: HFColors.calorie,
                          borderRadius: HFRadius.full,
                          border: Border.all(color: Colors.white, width: 1.2),
                        ),
                        child: Text(
                          widget.badgeText!,
                          style: const TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                widget.label,
                maxLines: 2,
                textAlign: TextAlign.center,
                overflow: TextOverflow.ellipsis,
                style: HFTypography.caption(context).copyWith(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  height: 1.2,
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

/// 5. Nút nổi (Floating Action Button) theo ngôn ngữ Emerald Glassmorphism.
class HFFloatingActionButton extends StatelessWidget {
  const HFFloatingActionButton({
    super.key,
    required this.icon,
    required this.onPressed,
    this.label,
    this.tooltip,
    this.isLoading = false,
  });

  final IconData icon;
  final VoidCallback? onPressed;
  final String? label;
  final String? tooltip;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    final isDark = HFColors.isDark(context);
    final enabled = onPressed != null && !isLoading;

    final body = HFPressScale(
      enabled: enabled,
      onTap: enabled
          ? () {
              HapticFeedback.lightImpact();
              onPressed?.call();
            }
          : null,
      child: Container(
        height: 54,
        padding: EdgeInsets.symmetric(horizontal: label != null ? 20 : 15),
        decoration: BoxDecoration(
          gradient: HFColors.emeraldButtonGradient,
          borderRadius: HFRadius.full,
          border: Border.all(color: Colors.white.withValues(alpha: 0.28), width: 1.2),
          boxShadow: HFShadows.glow(HFColors.primary, isDark: isDark, blur: 20),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (isLoading)
              const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2.2, color: Colors.white),
              )
            else
              Icon(icon, color: Colors.white, size: 22),
            if (label != null) ...[
              const SizedBox(width: 8),
              Text(
                label!,
                style: HFTypography.bodyMedium(context, color: Colors.white)
                    .copyWith(fontWeight: FontWeight.w700),
              ),
            ],
          ],
        ),
      ),
    );

    return tooltip != null ? Tooltip(message: tooltip!, child: body) : body;
  }
}

/// 6. Segmented Control mượt cho bộ lọc kỳ hạn / chế độ xem.
class HFSegmentedControl<T> extends StatelessWidget {
  const HFSegmentedControl({
    super.key,
    required this.segments,
    required this.selected,
    required this.onChanged,
    this.darkBackdrop = false,
  });

  final List<({T value, String label, IconData? icon})> segments;
  final T selected;
  final ValueChanged<T> onChanged;
  final bool darkBackdrop;

  @override
  Widget build(BuildContext context) {
    final isDark = HFColors.isDark(context);
    final containerBg = darkBackdrop
        ? Colors.white.withValues(alpha: 0.14)
        : (isDark
            ? HFColors.darkSurfaceElevated
            : HFColors.mint.withValues(alpha: 0.65));

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: containerBg,
        borderRadius: HFRadius.full,
        border: Border.all(
          color: darkBackdrop
              ? Colors.white.withValues(alpha: 0.18)
              : HFColors.borderOf(context),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final seg in segments)
            Expanded(
              child: GestureDetector(
                onTap: () {
                  if (seg.value != selected) {
                    HapticFeedback.selectionClick();
                    onChanged(seg.value);
                  }
                },
                child: AnimatedContainer(
                  duration: HFMotion.of(context, HFMotion.fast),
                  curve: HFMotion.standard,
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  decoration: BoxDecoration(
                    color: seg.value == selected
                        ? (darkBackdrop
                            ? Colors.white
                            : (isDark ? HFColors.primary : Colors.white))
                        : Colors.transparent,
                    borderRadius: HFRadius.full,
                    boxShadow: seg.value == selected
                        ? HFShadows.soft(isDark: isDark)
                        : null,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (seg.icon != null) ...[
                        Icon(
                          seg.icon,
                          size: 14,
                          color: seg.value == selected
                              ? (isDark && !darkBackdrop
                                  ? Colors.white
                                  : HFColors.primary)
                              : (darkBackdrop
                                  ? Colors.white70
                                  : HFColors.textSecondaryOf(context)),
                        ),
                        const SizedBox(width: 4),
                      ],
                      Flexible(
                        child: Text(
                          seg.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: HFTypography.fontFamily,
                            fontSize: 12.5,
                            fontWeight: seg.value == selected
                                ? FontWeight.w700
                                : FontWeight.w500,
                            color: seg.value == selected
                                ? (isDark && !darkBackdrop
                                    ? Colors.white
                                    : HFColors.primary)
                                : (darkBackdrop
                                    ? Colors.white70
                                    : HFColors.textSecondaryOf(context)),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
