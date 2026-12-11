import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/pose_telemetry_response.dart';
import '../services/web_pose_client.dart';

/// CustomPainter vẽ bbox, khung xương chuẩn hóa `[0, 1]` và pin đánh số `1..4`
/// khớp với `Image.memory(..., fit: BoxFit.contain)` trên giao diện Web.
class WebPoseSkeletonPainter extends CustomPainter {
  const WebPoseSkeletonPainter({required this.frame});

  final ColabPlaybackFrame frame;

  static const List<(String, String)> _skeletonEdges = <(String, String)>[
    ('left_shoulder', 'right_shoulder'),
    ('left_hip', 'right_hip'),
    ('left_shoulder', 'left_hip'),
    ('right_shoulder', 'right_hip'),
    ('left_shoulder', 'left_elbow'),
    ('left_elbow', 'left_wrist'),
    ('right_shoulder', 'right_elbow'),
    ('right_elbow', 'right_wrist'),
    ('left_hip', 'left_knee'),
    ('left_knee', 'left_ankle'),
    ('right_hip', 'right_knee'),
    ('right_knee', 'right_ankle'),
  ];

  static String _toSnakeCase(String anchor) {
    final buf = StringBuffer();
    for (var i = 0; i < anchor.length; i++) {
      final ch = anchor[i];
      if (ch.toUpperCase() == ch && ch.toLowerCase() != ch && i > 0) {
        buf.write('_');
      }
      buf.write(ch.toLowerCase());
    }
    return buf.toString();
  }

  Rect _containedImageRect(Size canvasSize) {
    final imgW = math.max(1.0, frame.width.toDouble());
    final imgH = math.max(1.0, frame.height.toDouble());
    final scale = math.min(canvasSize.width / imgW, canvasSize.height / imgH);
    final drawW = imgW * scale;
    final drawH = imgH * scale;
    final dx = (canvasSize.width - drawW) / 2.0;
    final dy = (canvasSize.height - drawH) / 2.0;
    return Rect.fromLTWH(dx, dy, drawW, drawH);
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final rect = _containedImageRect(size);

    Offset mapNorm(double nx, double ny) => Offset(
      rect.left + nx.clamp(0.0, 1.0) * rect.width,
      rect.top + ny.clamp(0.0, 1.0) * rect.height,
    );

    final box = frame.bbox;
    if (box != null) {
      final tl = mapNorm(box.left, box.top);
      final br = mapNorm(box.right, box.bottom);
      canvas.drawRect(
        Rect.fromPoints(tl, br),
        Paint()
          ..color = const Color(0xFFFACC15)
          ..strokeWidth = 2.0
          ..style = PaintingStyle.stroke,
      );
    }

    final bonePaint = Paint()
      ..color = const Color(0xFF38BDF8)
      ..strokeWidth = 2.8
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    for (final (aKey, bKey) in _skeletonEdges) {
      if (!frame.visibleKeys.contains(aKey) ||
          !frame.visibleKeys.contains(bKey)) {
        continue;
      }
      final a = frame.keypoints[aKey];
      final b = frame.keypoints[bKey];
      if (a == null || b == null) continue;
      canvas.drawLine(mapNorm(a.dx, a.dy), mapNorm(b.dx, b.dy), bonePaint);
    }

    final dotFill = Paint()..color = const Color(0xFF10B981);
    final dotBorder = Paint()
      ..color = Colors.white
      ..strokeWidth = 1.4
      ..style = PaintingStyle.stroke;

    for (final key in frame.visibleKeys) {
      final pt = frame.keypoints[key];
      if (pt == null) continue;
      final center = mapNorm(pt.dx, pt.dy);
      canvas.drawCircle(center, 4.2, dotFill);
      canvas.drawCircle(center, 4.2, dotBorder);
    }

    for (final PoseLiveMetric metric in frame.telemetry.liveMetrics) {
      final pin = metric.pinNumber;
      final anchor = metric.anchorLandmark;
      if (pin == null || anchor == null) continue;
      final key = _toSnakeCase(anchor);
      if (!frame.visibleKeys.contains(key)) continue;
      final pt = frame.keypoints[key];
      if (pt == null) continue;
      _drawPin(canvas, size, mapNorm(pt.dx, pt.dy), pin);
    }
  }

  void _drawPin(Canvas canvas, Size size, Offset anchor, int pin) {
    const r = 9.5;
    final cx = (anchor.dx - 12.0).clamp(r + 2.0, size.width - r - 2.0);
    final cy = (anchor.dy - 12.0).clamp(r + 2.0, size.height - r - 2.0);
    final center = Offset(cx, cy);
    canvas.drawCircle(center, r, Paint()..color = const Color(0xFFFACC15));
    final tp = TextPainter(
      text: TextSpan(
        text: '$pin',
        style: const TextStyle(
          color: Color(0xFF0F172A),
          fontSize: 10,
          fontWeight: FontWeight.w900,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, Offset(cx - tp.width / 2, cy - tp.height / 2));
  }

  @override
  bool shouldRepaint(covariant WebPoseSkeletonPainter oldDelegate) {
    return oldDelegate.frame != frame;
  }
}
