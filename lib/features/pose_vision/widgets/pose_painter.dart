import 'dart:io';
import 'dart:math' as math;

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';

import '../../../../theme/app_theme.dart';
import '../models/pose_telemetry_response.dart';

/// CustomPainter vẽ khung xương chuẩn từng pixel chồng khớp lên `CameraPreview`
/// (tương thích `BoxFit.cover`, tự động hoán đổi kích thước khi xoay 90°/270° trên Android
/// và lật gương trục X khi dùng camera trước).
class PosePainter extends CustomPainter {
  PosePainter({
    required this.poses,
    required this.imageSize,
    required this.rotation,
    required this.cameraLensDirection,
    required this.showAngles,
    required this.elbowAngle,
    required this.bodyLineAngle,
    required this.preferLeftSide,
    this.liveMetrics = const <PoseLiveMetric>[],
    this.plumbLines = const <PosePlumbLine>[],
  });

  final List<Pose> poses;
  final Size imageSize;
  final InputImageRotation rotation;
  final CameraLensDirection cameraLensDirection;
  final bool showAngles;
  final double elbowAngle;
  final double bodyLineAngle;
  final bool preferLeftSide;
  final List<PoseLiveMetric> liveMetrics;
  final List<PosePlumbLine> plumbLines;

  static const double highConfidenceThreshold = 0.6;

  static const List<(PoseLandmarkType, PoseLandmarkType)> _boneConnections =
      <(PoseLandmarkType, PoseLandmarkType)>[
        // Khung thân trên
        (PoseLandmarkType.leftShoulder, PoseLandmarkType.rightShoulder),
        (PoseLandmarkType.leftHip, PoseLandmarkType.rightHip),
        (PoseLandmarkType.leftShoulder, PoseLandmarkType.leftHip),
        (PoseLandmarkType.rightShoulder, PoseLandmarkType.rightHip),
        // Cánh tay trái
        (PoseLandmarkType.leftShoulder, PoseLandmarkType.leftElbow),
        (PoseLandmarkType.leftElbow, PoseLandmarkType.leftWrist),
        // Cánh tay phải
        (PoseLandmarkType.rightShoulder, PoseLandmarkType.rightElbow),
        (PoseLandmarkType.rightElbow, PoseLandmarkType.rightWrist),
        // Chân trái
        (PoseLandmarkType.leftHip, PoseLandmarkType.leftKnee),
        (PoseLandmarkType.leftKnee, PoseLandmarkType.leftAnkle),
        (PoseLandmarkType.leftAnkle, PoseLandmarkType.leftHeel),
        (PoseLandmarkType.leftHeel, PoseLandmarkType.leftFootIndex),
        // Chân phải
        (PoseLandmarkType.rightHip, PoseLandmarkType.rightKnee),
        (PoseLandmarkType.rightKnee, PoseLandmarkType.rightAnkle),
        (PoseLandmarkType.rightAnkle, PoseLandmarkType.rightHeel),
        (PoseLandmarkType.rightHeel, PoseLandmarkType.rightFootIndex),
      ];

  static final Map<String, PoseLandmarkType> _landmarkByName =
      <String, PoseLandmarkType>{
        for (final t in PoseLandmarkType.values) t.name: t,
      };

  static const Set<PoseLandmarkType> _renderedJoints = <PoseLandmarkType>{
    PoseLandmarkType.nose,
    PoseLandmarkType.leftShoulder,
    PoseLandmarkType.rightShoulder,
    PoseLandmarkType.leftElbow,
    PoseLandmarkType.rightElbow,
    PoseLandmarkType.leftWrist,
    PoseLandmarkType.rightWrist,
    PoseLandmarkType.leftHip,
    PoseLandmarkType.rightHip,
    PoseLandmarkType.leftKnee,
    PoseLandmarkType.rightKnee,
    PoseLandmarkType.leftAnkle,
    PoseLandmarkType.rightAnkle,
  };

  bool get _isQuarterTurnOnAndroid {
    if (Platform.isIOS) {
      return rotation == InputImageRotation.rotation90deg ||
          rotation == InputImageRotation.rotation270deg ? false : true;
    }
    return rotation == InputImageRotation.rotation90deg ||
        rotation == InputImageRotation.rotation270deg;
  }

  /// Chuyển tọa độ `(x, y)` từ hệ quy chiếu ảnh ML Kit sang hệ tọa độ Canvas
  /// đang hiển thị `CameraPreview` theo chế độ lấp đầy `BoxFit.cover`.
  Offset _mapPoint(double x, double y, Size canvasSize) {
    if (imageSize.width <= 0 || imageSize.height <= 0) {
      return Offset.zero;
    }

    final swapAxes = Platform.isIOS
        ? (rotation != InputImageRotation.rotation90deg &&
              rotation != InputImageRotation.rotation270deg &&
              rotation != InputImageRotation.rotation0deg &&
              rotation != InputImageRotation.rotation180deg)
        : _isQuarterTurnOnAndroid;

    final double sourceWidth;
    final double sourceHeight;
    if (Platform.isAndroid &&
        (rotation == InputImageRotation.rotation90deg ||
            rotation == InputImageRotation.rotation270deg)) {
      sourceWidth = imageSize.height;
      sourceHeight = imageSize.width;
    } else if (swapAxes) {
      sourceWidth = imageSize.height;
      sourceHeight = imageSize.width;
    } else {
      sourceWidth = imageSize.width;
      sourceHeight = imageSize.height;
    }

    var transformedX = x;
    var transformedY = y;

    if (Platform.isIOS) {
      switch (rotation) {
        case InputImageRotation.rotation90deg:
          transformedX = x;
          transformedY = y;
          break;
        case InputImageRotation.rotation270deg:
          transformedX = sourceWidth - x;
          transformedY = sourceHeight - y;
          break;
        case InputImageRotation.rotation180deg:
          transformedX = sourceWidth - x;
          transformedY = sourceHeight - y;
          break;
        case InputImageRotation.rotation0deg:
          transformedX = x;
          transformedY = y;
          break;
      }
    }

    // Lật gương trục X khi hiển thị camera trước.
    if (cameraLensDirection == CameraLensDirection.front) {
      transformedX = sourceWidth - transformedX;
    }

    // Tính hệ số phóng đồng nhất theo BoxFit.cover + bù phần crop ở giữa.
    final scale = math.max(
      canvasSize.width / sourceWidth,
      canvasSize.height / sourceHeight,
    );
    final scaledWidth = sourceWidth * scale;
    final scaledHeight = sourceHeight * scale;
    final dx = (canvasSize.width - scaledWidth) / 2.0;
    final dy = (canvasSize.height - scaledHeight) / 2.0;

    return Offset(dx + transformedX * scale, dy + transformedY * scale);
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (poses.isEmpty || imageSize.isEmpty || size.isEmpty) return;

    final strongLinePaint = Paint()
      ..color = const Color(0xFF10B981)
      ..strokeWidth = 3.4
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    final weakLinePaint = Paint()
      ..color = const Color(0xFF10B981).withValues(alpha: 0.24)
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    final strongFillPaint = Paint()
      ..color = const Color(0xFF34D399)
      ..style = PaintingStyle.fill;

    final strongBorderPaint = Paint()
      ..color = Colors.white
      ..strokeWidth = 1.8
      ..style = PaintingStyle.stroke;

    final weakFillPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.25)
      ..style = PaintingStyle.fill;

    final weakBorderPaint = Paint()
      ..color = const Color(0xFF10B981).withValues(alpha: 0.30)
      ..strokeWidth = 1.2
      ..style = PaintingStyle.stroke;

    for (final pose in poses) {
      // 1. Vẽ các đoạn xương nối giữa các khớp.
      for (final (startType, endType) in _boneConnections) {
        final start = pose.landmarks[startType];
        final end = pose.landmarks[endType];
        if (start == null || end == null) continue;

        final p1 = _mapPoint(start.x, start.y, size);
        final p2 = _mapPoint(end.x, end.y, size);
        final isConfident =
            start.likelihood >= highConfidenceThreshold &&
            end.likelihood >= highConfidenceThreshold;

        canvas.drawLine(p1, p2, isConfident ? strongLinePaint : weakLinePaint);
      }

      // 2. Vẽ các khớp (chấm tròn có viền).
      for (final type in _renderedJoints) {
        final lm = pose.landmarks[type];
        if (lm == null) continue;

        final center = _mapPoint(lm.x, lm.y, size);
        final isConfident = lm.likelihood >= highConfidenceThreshold;
        final radius = isConfident ? 5.2 : 3.8;

        canvas.drawCircle(
          center,
          radius,
          isConfident ? strongFillPaint : weakFillPaint,
        );
        canvas.drawCircle(
          center,
          radius,
          isConfident ? strongBorderPaint : weakBorderPaint,
        );
      }

      // 3. Vẽ nhãn số đo góc trực tiếp cạnh khớp khuỷu tay và khớp hông (nếu bật).
      if (showAngles) {
        final elbowLandmark = pose.landmarks[
          preferLeftSide
              ? PoseLandmarkType.leftElbow
              : PoseLandmarkType.rightElbow
        ];
        if (elbowLandmark != null &&
            elbowLandmark.likelihood >= 0.5 &&
            elbowAngle > 0.5) {
          final pos = _mapPoint(elbowLandmark.x, elbowLandmark.y, size);
          _drawAngleTag(
            canvas,
            size,
            anchor: pos,
            label: '${elbowAngle.round()}°',
            accentColor: const Color(0xFF38BDF8),
          );
        }

        final hipLandmark = pose.landmarks[
          preferLeftSide ? PoseLandmarkType.leftHip : PoseLandmarkType.rightHip
        ];
        if (hipLandmark != null &&
            hipLandmark.likelihood >= 0.5 &&
            bodyLineAngle > 0.5) {
          final pos = _mapPoint(hipLandmark.x, hipLandmark.y, size);
          _drawAngleTag(
            canvas,
            size,
            anchor: pos,
            label: '${bodyLineAngle.round()}°',
            accentColor: const Color(0xFFFBBF24),
          );
        }

        // 4. Vẽ pin đánh số 1..4 lên các khớp mục tiêu (tương thích panel Live).
        for (final metric in liveMetrics) {
          final pin = metric.pinNumber;
          final anchorName = metric.anchorLandmark;
          if (pin == null || anchorName == null) continue;
          final anchorType = _landmarkByName[anchorName];
          if (anchorType == null) continue;
          final lm = pose.landmarks[anchorType];
          if (lm == null || lm.likelihood < 0.5) continue;
          final pos = _mapPoint(lm.x, lm.y, size);
          _drawCalloutPin(canvas, size, anchor: pos, pinNumber: pin);
        }
      }
    }

    // 5. Vẽ đường gióng dọc tham chiếu nếu có.
    for (final line in plumbLines) {
      final x = (line.xNorm.clamp(0.0, 1.0)) * size.width;
      final plumbPaint = Paint()
        ..color = Colors.white.withValues(alpha: 0.45)
        ..strokeWidth = 1.4;
      const dashLen = 6.0;
      const gapLen = 5.0;
      for (var y = 0.0; y < size.height; y += dashLen + gapLen) {
        canvas.drawLine(
          Offset(x, y),
          Offset(x, math.min(y + dashLen, size.height)),
          plumbPaint,
        );
      }
    }
  }

  void _drawCalloutPin(
    Canvas canvas,
    Size canvasSize, {
    required Offset anchor,
    required int pinNumber,
  }) {
    const radius = 10.0;
    final cx = (anchor.dx - 16.0).clamp(radius + 4.0, canvasSize.width - radius - 4.0);
    final cy = (anchor.dy - 14.0).clamp(radius + 4.0, canvasSize.height - radius - 4.0);
    final center = Offset(cx, cy);

    canvas.drawCircle(
      center,
      radius,
      Paint()..color = const Color(0xFFFACC15),
    );
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = const Color(0xFF0F172A)
        ..strokeWidth = 1.4
        ..style = PaintingStyle.stroke,
    );

    final tp = TextPainter(
      text: TextSpan(
        text: '$pinNumber',
        style: const TextStyle(
          fontFamily: AppTheme.fontFamily,
          color: Color(0xFF0F172A),
          fontSize: 10.5,
          fontWeight: FontWeight.w900,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, Offset(cx - tp.width / 2, cy - tp.height / 2));
  }

  void _drawAngleTag(
    Canvas canvas,
    Size canvasSize, {
    required Offset anchor,
    required String label,
    required Color accentColor,
  }) {
    final textPainter = TextPainter(
      text: TextSpan(
        text: label,
        style: const TextStyle(
          fontFamily: AppTheme.fontFamily,
          color: Colors.white,
          fontSize: 11.5,
          fontWeight: FontWeight.w800,
          height: 1.1,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();

    const padH = 7.0;
    const padV = 3.5;
    final boxW = textPainter.width + padH * 2;
    final boxH = textPainter.height + padV * 2;

    final left = (anchor.dx + 10.0).clamp(6.0, canvasSize.width - boxW - 6.0);
    final top = (anchor.dy - boxH / 2).clamp(
      6.0,
      canvasSize.height - boxH - 6.0,
    );

    final rrect = RRect.fromRectAndRadius(
      Rect.fromLTWH(left, top, boxW, boxH),
      const Radius.circular(8),
    );

    final bgPaint = Paint()
      ..color = const Color(0xCC0F172A)
      ..style = PaintingStyle.fill;
    final borderPaint = Paint()
      ..color = accentColor.withValues(alpha: 0.85)
      ..strokeWidth = 1.2
      ..style = PaintingStyle.stroke;

    canvas.drawRRect(rrect, bgPaint);
    canvas.drawRRect(rrect, borderPaint);
    textPainter.paint(canvas, Offset(left + padH, top + padV));
  }

  @override
  bool shouldRepaint(covariant PosePainter oldDelegate) {
    return oldDelegate.poses != poses ||
        oldDelegate.imageSize != imageSize ||
        oldDelegate.rotation != rotation ||
        oldDelegate.cameraLensDirection != cameraLensDirection ||
        oldDelegate.showAngles != showAngles ||
        oldDelegate.elbowAngle != elbowAngle ||
        oldDelegate.bodyLineAngle != bodyLineAngle ||
        oldDelegate.preferLeftSide != preferLeftSide ||
        oldDelegate.liveMetrics != liveMetrics ||
        oldDelegate.plumbLines != plumbLines;
  }
}
