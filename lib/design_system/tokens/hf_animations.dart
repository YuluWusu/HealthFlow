import 'package:flutter/material.dart';

import 'hf_colors.dart';
import 'hf_spacing.dart';

/// Quy chuẩn chuyển động thống nhất của HealthFlow (150–400ms, tôn trọng Reduced Motion).
class HFMotion {
  const HFMotion._();

  static const Duration instant = Duration(milliseconds: 150);
  static const Duration fast = Duration(milliseconds: 220);
  static const Duration normal = Duration(milliseconds: 300);
  static const Duration slow = Duration(milliseconds: 400);
  static const Duration chart = Duration(milliseconds: 650);

  static const Curve standard = Curves.easeOutCubic;
  static const Curve emphasized = Curves.easeOutBack;
  static const Curve gentle = Curves.easeInOutCubic;

  /// Kiểm tra người dùng có bật chế độ giảm chuyển động trên hệ điều hành không.
  static bool reduceMotion(BuildContext context) {
    final mq = MediaQuery.maybeOf(context);
    return mq != null && (mq.disableAnimations || mq.accessibleNavigation);
  }

  /// Trả về [Duration.zero] khi bật giảm chuyển động, ngược lại trả [duration].
  static Duration of(BuildContext context, Duration duration) =>
      reduceMotion(context) ? Duration.zero : duration;
}

/// Hiệu ứng xuất hiện nhẹ (Fade + Slide lên 10px) cho thẻ và khu vực nội dung.
/// Tự động tắt chuyển động nếu người dùng bật Reduced Motion.
class HFEntrance extends StatefulWidget {
  const HFEntrance({
    super.key,
    required this.child,
    this.delay = Duration.zero,
    this.duration = HFMotion.normal,
    this.offsetY = 12,
  });

  final Widget child;
  final Duration delay;
  final Duration duration;
  final double offsetY;

  @override
  State<HFEntrance> createState() => _HFEntranceState();
}

class _HFEntranceState extends State<HFEntrance>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _opacity;
  late final Animation<double> _translateY;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: widget.duration);
    _opacity = CurvedAnimation(parent: _controller, curve: HFMotion.standard);
    _translateY = Tween<double>(begin: widget.offsetY, end: 0).animate(
      CurvedAnimation(parent: _controller, curve: HFMotion.standard),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (HFMotion.reduceMotion(context)) {
      _controller.value = 1;
    } else if (widget.delay == Duration.zero) {
      _controller.forward();
    } else {
      Future<void>.delayed(widget.delay, () {
        if (mounted) _controller.forward();
      });
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      child: widget.child,
      builder: (context, child) => Opacity(
        opacity: _opacity.value,
        child: Transform.translate(
          offset: Offset(0, _translateY.value),
          child: child,
        ),
      ),
    );
  }
}

/// Micro-interaction nhấn co nhẹ (0.96x) dùng chung cho nút và thẻ tương tác.
class HFPressScale extends StatefulWidget {
  const HFPressScale({
    super.key,
    required this.child,
    this.onTap,
    this.enabled = true,
    this.pressedScale = 0.96,
  });

  final Widget child;
  final VoidCallback? onTap;
  final bool enabled;
  final double pressedScale;

  @override
  State<HFPressScale> createState() => _HFPressScaleState();
}

class _HFPressScaleState extends State<HFPressScale> {
  bool _pressed = false;

  void _setPressed(bool v) {
    if (!widget.enabled || widget.onTap == null) return;
    if (_pressed == v) return;
    setState(() => _pressed = v);
  }

  @override
  Widget build(BuildContext context) {
    final duration = HFMotion.of(context, HFMotion.instant);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => _setPressed(true),
      onTapUp: (_) => _setPressed(false),
      onTapCancel: () => _setPressed(false),
      onTap: widget.enabled ? widget.onTap : null,
      child: AnimatedScale(
        scale: _pressed ? widget.pressedScale : 1.0,
        duration: duration,
        curve: HFMotion.standard,
        child: widget.child,
      ),
    );
  }
}

/// Khối Loading Skeleton mượt theo tông xanh ngọc của hệ thống.
class HFSkeletonBox extends StatefulWidget {
  const HFSkeletonBox({
    super.key,
    required this.height,
    this.width = double.infinity,
    this.radius = HFRadius.md,
  });

  final double height;
  final double width;
  final double radius;

  @override
  State<HFSkeletonBox> createState() => _HFSkeletonBoxState();
}

class _HFSkeletonBoxState extends State<HFSkeletonBox>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = HFColors.isDark(context);
    final baseColor = isDark
        ? Colors.white.withValues(alpha: 0.06)
        : HFColors.mint.withValues(alpha: 0.7);
    final highlightColor = isDark
        ? Colors.white.withValues(alpha: 0.12)
        : HFColors.softMint;

    if (HFMotion.reduceMotion(context)) {
      return Container(
        width: widget.width,
        height: widget.height,
        decoration: BoxDecoration(
          color: baseColor,
          borderRadius: BorderRadius.circular(widget.radius),
        ),
      );
    }

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        return Container(
          width: widget.width,
          height: widget.height,
          decoration: BoxDecoration(
            color: Color.lerp(baseColor, highlightColor, _controller.value),
            borderRadius: BorderRadius.circular(widget.radius),
          ),
        );
      },
    );
  }
}
