import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../services/interactive_tour_service.dart';
import '../theme/app_theme.dart';

/// Lớp phủ hướng dẫn tương tác dạng Spotlight (khoét sáng đúng nút đích):
/// - Khóa mọi thao tác bên ngoài vùng sáng để dẫn dắt người dùng làm đúng bước.
/// - Cho phép chạm xuyên qua đúng vùng khoét sáng để thực hiện thao tác thật.
/// - Luôn có 2 lựa chọn rõ ràng: "Bỏ qua bước" và "Tôi đã biết rồi".
class InteractiveTourOverlay extends StatefulWidget {
  const InteractiveTourOverlay({
    super.key,
    required this.step,
    required this.stepIndex,
    required this.totalSteps,
    required this.targetKey,
    required this.onSkipStep,
    required this.onDismissAll,
    required this.onComplete,
  });

  final InteractiveTourStep step;
  final int stepIndex;
  final int totalSteps;
  final GlobalKey? targetKey;
  final VoidCallback onSkipStep;
  final VoidCallback onDismissAll;
  final VoidCallback onComplete;

  @override
  State<InteractiveTourOverlay> createState() => _InteractiveTourOverlayState();
}

class _InteractiveTourOverlayState extends State<InteractiveTourOverlay> {
  Rect? _holeRect;

  @override
  void initState() {
    super.initState();
    _scheduleMeasure();
  }

  @override
  void didUpdateWidget(covariant InteractiveTourOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.step.id != widget.step.id ||
        oldWidget.targetKey != widget.targetKey) {
      _scheduleMeasure();
    }
  }

  void _scheduleMeasure() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _measureTarget();
    });
  }

  void _measureTarget() {
    final key = widget.targetKey;
    if (key == null) {
      if (_holeRect != null) setState(() => _holeRect = null);
      return;
    }
    final targetContext = key.currentContext;
    final overlayBox = context.findRenderObject() as RenderBox?;
    if (targetContext == null || overlayBox == null || !overlayBox.hasSize) {
      if (_holeRect != null) setState(() => _holeRect = null);
      return;
    }
    final targetBox = targetContext.findRenderObject() as RenderBox?;
    if (targetBox == null || !targetBox.hasSize) return;

    final topLeft = targetBox.localToGlobal(
      Offset.zero,
      ancestor: overlayBox,
    );
    final nextRect = (topLeft & targetBox.size).inflate(4);
    if (_holeRect != nextRect) {
      setState(() => _holeRect = nextRect);
    }
  }

  @override
  Widget build(BuildContext context) {
    // Tự đo lại nếu xoay màn hình hoặc kích thước thay đổi.
    _scheduleMeasure();

    final isLast = widget.step.targetTabToTap == null;
    final media = MediaQuery.of(context);
    final size = media.size;
    final isLandscape = size.width > size.height;
    final hole = isLast ? null : _holeRect;

    // Tính vị trí đặt hộp thoại hướng dẫn sao cho KHÔNG che khuất vùng khoét sáng.
    Alignment cardAlignment = Alignment.center;
    EdgeInsets cardMargin = const EdgeInsets.symmetric(horizontal: 20, vertical: 24);
    if (hole != null) {
      if (isLandscape) {
        final onLeft = hole.center.dx < size.width / 2;
        cardAlignment = onLeft ? Alignment.centerRight : Alignment.centerLeft;
        cardMargin = EdgeInsets.only(
          left: onLeft ? (hole.right + 16).clamp(16.0, size.width * 0.45) : 20,
          right: onLeft ? 20 : (size.width - hole.left + 16).clamp(16.0, size.width * 0.45),
          top: 14,
          bottom: 14,
        );
      } else {
        final inBottomHalf = hole.center.dy > size.height * 0.5;
        cardAlignment =
            inBottomHalf ? Alignment.bottomCenter : Alignment.topCenter;
        cardMargin = EdgeInsets.only(
          left: 18,
          right: 18,
          bottom: inBottomHalf
              ? (size.height - hole.top + 16).clamp(24.0, size.height * 0.5)
              : 24,
          top: inBottomHalf
              ? 24
              : (hole.bottom + 16).clamp(24.0, size.height * 0.5),
        );
      }
    }

    return Stack(
      key: const ValueKey('interactive_tour_overlay'),
      fit: StackFit.expand,
      children: [
        // Lớp màn tối khoét lỗ: khóa chạm ngoài vùng sáng, cho chạm xuyên qua đúng lỗ sáng.
        _HoleHitTestBlocker(
          holeRect: hole,
          child: CustomPaint(
            painter: _SpotlightScrimPainter(holeRect: hole),
            child: const SizedBox.expand(),
          ),
        ),
        // Thẻ hướng dẫn nổi
        SafeArea(
          child: Align(
            alignment: cardAlignment,
            child: Padding(
              padding: cardMargin,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: 420,
                  maxHeight: (size.height -
                          media.padding.vertical -
                          cardMargin.vertical)
                      .clamp(200.0, 580.0),
                ),
                child: Material(
                  color: Colors.white,
                  elevation: 14,
                  borderRadius: BorderRadius.circular(22),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          width: double.infinity,
                          child: Wrap(
                            spacing: 8,
                            runSpacing: 4,
                            alignment: WrapAlignment.spaceBetween,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFE0F2FE),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Text(
                                  'Bước ${widget.stepIndex + 1} / ${widget.totalSteps}',
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w800,
                                    color: Color(0xFF0284C7),
                                  ),
                                ),
                              ),
                              if (!isLast)
                                TextButton(
                                  key: const ValueKey('tour_skip_all_btn'),
                                  onPressed: widget.onDismissAll,
                                  style: TextButton.styleFrom(
                                    visualDensity: VisualDensity.compact,
                                    foregroundColor: AppTheme.textSecondary,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 4,
                                    ),
                                  ),
                                  child: const Text(
                                    'Tôi đã biết rồi',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 8),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: (widget.stepIndex + 1) / widget.totalSteps,
                            minHeight: 5,
                            backgroundColor: const Color(0xFFE2E8F0),
                            valueColor: const AlwaysStoppedAnimation(
                              Color(0xFF0284C7),
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Flexible(
                          child: SingleChildScrollView(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  widget.step.title,
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                    color: AppTheme.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  widget.step.description,
                                  style: const TextStyle(
                                    fontSize: 13,
                                    color: AppTheme.textSecondary,
                                    height: 1.45,
                                  ),
                                ),
                                const SizedBox(height: 10),
                                Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 9,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFF0FDF4),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: const Color(0xFF10B981)
                                          .withValues(alpha: 0.35),
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      const Icon(
                                        Icons.touch_app_rounded,
                                        size: 18,
                                        color: Color(0xFF059669),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          widget.step.actionHint,
                                          style: const TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                            color: Color(0xFF065F46),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            if (!isLast)
                              OutlinedButton.icon(
                                key: const ValueKey('tour_skip_step_btn'),
                                onPressed: widget.onSkipStep,
                                icon: const Icon(
                                  Icons.skip_next_rounded,
                                  size: 18,
                                ),
                                label: const Text(
                                  'Bỏ qua bước',
                                  style: TextStyle(fontWeight: FontWeight.bold),
                                ),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: const Color(0xFF0284C7),
                                  side: BorderSide(
                                    color: const Color(0xFF0284C7)
                                        .withValues(alpha: 0.4),
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                              )
                            else
                              Expanded(
                                child: ElevatedButton.icon(
                                  key: const ValueKey('tour_finish_btn'),
                                  onPressed: widget.onComplete,
                                  icon: const Icon(
                                    Icons.check_circle_outline_rounded,
                                    size: 19,
                                  ),
                                  label: const Text(
                                    'Bắt đầu sử dụng',
                                    style:
                                        TextStyle(fontWeight: FontWeight.bold),
                                  ),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: const Color(0xFF059669),
                                    foregroundColor: Colors.white,
                                    minimumSize: const Size.fromHeight(44),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Vẽ lớp nền tối xung quanh và khoét sáng bo góc kèm viền nổi bật quanh mục tiêu.
class _SpotlightScrimPainter extends CustomPainter {
  const _SpotlightScrimPainter({required this.holeRect});

  final Rect? holeRect;

  @override
  void paint(Canvas canvas, Size size) {
    final fullRect = Offset.zero & size;
    final scrimPaint = Paint()..color = Colors.black.withValues(alpha: 0.72);

    if (holeRect == null) {
      canvas.drawRect(fullRect, scrimPaint);
      return;
    }

    final outer = Path()..addRect(fullRect);
    final inner = Path()
      ..addRRect(RRect.fromRectAndRadius(holeRect!, const Radius.circular(16)));
    final combined = Path.combine(PathOperation.difference, outer, inner);
    canvas.drawPath(combined, scrimPaint);

    // Viền sáng nổi bật quanh vùng khoét
    final ringPaint = Paint()
      ..color = const Color(0xFF38BDF8)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6;
    canvas.drawRRect(
      RRect.fromRectAndRadius(holeRect!, const Radius.circular(16)),
      ringPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _SpotlightScrimPainter oldDelegate) {
    return oldDelegate.holeRect != holeRect;
  }
}

/// RenderObject chặn mọi chạm bên ngoài [holeRect] nhưng cho phép thao tác
/// chạm xuyên qua đúng bên trong [holeRect] để người dùng bấm trực tiếp vào nút thật.
class _HoleHitTestBlocker extends SingleChildRenderObjectWidget {
  const _HoleHitTestBlocker({
    required this.holeRect,
    required super.child,
  });

  final Rect? holeRect;

  @override
  RenderObject createRenderObject(BuildContext context) {
    return _RenderHoleHitTestBlocker(holeRect: holeRect);
  }

  @override
  void updateRenderObject(
    BuildContext context,
    covariant _RenderHoleHitTestBlocker renderObject,
  ) {
    renderObject.holeRect = holeRect;
  }
}

class _RenderHoleHitTestBlocker extends RenderProxyBox {
  _RenderHoleHitTestBlocker({this.holeRect});

  Rect? holeRect;

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    if (holeRect != null && holeRect!.contains(position)) {
      return false;
    }
    if (size.contains(position)) {
      result.add(BoxHitTestEntry(this, position));
      return true;
    }
    return false;
  }
}
