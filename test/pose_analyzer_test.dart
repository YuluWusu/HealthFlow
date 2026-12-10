import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';
import 'package:healthcare/features/pose_vision/models/pose_metrics.dart';
import 'package:healthcare/features/pose_vision/services/form_evaluator.dart';
import 'package:healthcare/features/pose_vision/services/pose_analyzer.dart';

/// Tạo một [Pose] tổng hợp với góc khuỷu tay, góc thân người (Vai-Hông-Cổ chân)
/// và góc nghiêng phương ngang chính xác để kiểm thử tất định.
Pose _buildSyntheticPose({
  required double leftElbowDeg,
  double rightElbowDeg = 170.0,
  double bodyLineDeg = 175.0,
  double horizonTiltDeg = 5.0,
  double leftLikelihood = 0.95,
  double rightLikelihood = 0.70,
}) {
  const shoulder = Offset(200, 200);
  const segLen = 100.0;

  // Trục Vai -> Hông nghiêng góc `horizonTiltDeg` so với phương ngang (0° = nằm ngang sang phải).
  final tiltRad = horizonTiltDeg * math.pi / 180.0;
  final hip = Offset(
    shoulder.dx + segLen * math.cos(tiltRad),
    shoulder.dy + segLen * math.sin(tiltRad),
  );

  // Vector Hông -> Vai có góc `tiltRad + pi`. Xoay thêm `bodyLineDeg` để đặt Đầu gối & Cổ chân.
  final hipToShoulderAngle = math.atan2(
    shoulder.dy - hip.dy,
    shoulder.dx - hip.dx,
  );
  final legAngle = hipToShoulderAngle + bodyLineDeg * math.pi / 180.0;
  final knee = Offset(
    hip.dx + segLen * math.cos(legAngle),
    hip.dy + segLen * math.sin(legAngle),
  );
  final ankle = Offset(
    hip.dx + 2.0 * segLen * math.cos(legAngle),
    hip.dy + 2.0 * segLen * math.sin(legAngle),
  );

  // Đặt Khuỷu tay thẳng đứng dưới Vai (vector Khuỷu -> Vai hướng lên -pi/2).
  const elbow = Offset(200, 300);
  final elbowToShoulderAngle = math.atan2(
    shoulder.dy - elbow.dy,
    shoulder.dx - elbow.dx,
  );
  final leftWristAngle =
      elbowToShoulderAngle + leftElbowDeg * math.pi / 180.0;
  final leftWrist = Offset(
    elbow.dx + segLen * math.cos(leftWristAngle),
    elbow.dy + segLen * math.sin(leftWristAngle),
  );

  final rightWristAngle =
      elbowToShoulderAngle + rightElbowDeg * math.pi / 180.0;
  final rightWrist = Offset(
    elbow.dx + segLen * math.cos(rightWristAngle),
    elbow.dy + segLen * math.sin(rightWristAngle),
  );

  PoseLandmark lm(
    PoseLandmarkType type,
    Offset p,
    double likelihood,
  ) {
    return PoseLandmark(
      type: type,
      x: p.dx,
      y: p.dy,
      z: 0.0,
      likelihood: likelihood,
    );
  }

  return Pose(
    landmarks: <PoseLandmarkType, PoseLandmark>{
      PoseLandmarkType.leftShoulder: lm(
        PoseLandmarkType.leftShoulder,
        shoulder,
        leftLikelihood,
      ),
      PoseLandmarkType.leftElbow: lm(
        PoseLandmarkType.leftElbow,
        elbow,
        leftLikelihood,
      ),
      PoseLandmarkType.leftWrist: lm(
        PoseLandmarkType.leftWrist,
        leftWrist,
        leftLikelihood,
      ),
      PoseLandmarkType.leftHip: lm(
        PoseLandmarkType.leftHip,
        hip,
        leftLikelihood,
      ),
      PoseLandmarkType.leftKnee: lm(
        PoseLandmarkType.leftKnee,
        knee,
        leftLikelihood,
      ),
      PoseLandmarkType.leftAnkle: lm(
        PoseLandmarkType.leftAnkle,
        ankle,
        leftLikelihood,
      ),
      PoseLandmarkType.rightShoulder: lm(
        PoseLandmarkType.rightShoulder,
        shoulder,
        rightLikelihood,
      ),
      PoseLandmarkType.rightElbow: lm(
        PoseLandmarkType.rightElbow,
        elbow,
        rightLikelihood,
      ),
      PoseLandmarkType.rightWrist: lm(
        PoseLandmarkType.rightWrist,
        rightWrist,
        rightLikelihood,
      ),
      PoseLandmarkType.rightHip: lm(
        PoseLandmarkType.rightHip,
        hip,
        rightLikelihood,
      ),
      PoseLandmarkType.rightKnee: lm(
        PoseLandmarkType.rightKnee,
        knee,
        rightLikelihood,
      ),
      PoseLandmarkType.rightAnkle: lm(
        PoseLandmarkType.rightAnkle,
        ankle,
        rightLikelihood,
      ),
    },
  );
}

void main() {
  group('PoseAnalyzer — Sinh cơ học, EMA & Đếm Rep / Hold Timer', () {
    test('Tính chính xác góc khớp phẳng và góc nghiêng phương ngang', () {
      expect(
        PoseAnalyzer.computeJointAngleDeg(
          const Offset(0, 100),
          const Offset(0, 0),
          const Offset(100, 0),
        ),
        closeTo(90.0, 1e-4),
      );

      expect(
        PoseAnalyzer.computeJointAngleDeg(
          const Offset(-100, 0),
          const Offset(0, 0),
          const Offset(100, 0),
        ),
        closeTo(180.0, 1e-4),
      );

      // Song song mặt đất -> 0 độ; thẳng đứng -> 90 độ.
      expect(
        PoseAnalyzer.computeHorizonTiltDeg(
          const Offset(100, 200),
          const Offset(300, 200),
        ),
        closeTo(0.0, 1e-4),
      );
      expect(
        PoseAnalyzer.computeHorizonTiltDeg(
          const Offset(100, 100),
          const Offset(100, 300),
        ),
        closeTo(90.0, 1e-4),
      );
    });

    test('Bộ lọc EMA (alpha = 0.4) khử nhiễu nhảy góc đột ngột', () {
      final analyzer = PoseAnalyzer(emaAlpha: 0.4);
      final t0 = DateTime(2026, 12, 10, 10, 0, 0);

      final m1 = analyzer.analyze(
        pose: _buildSyntheticPose(leftElbowDeg: 170.0),
        exerciseType: PoseExerciseType.pushup,
        timestamp: t0,
      );
      expect(m1.elbowAngle, closeTo(170.0, 0.05));

      // Khung hình nhiễu nhảy thẳng xuống 70° -> EMA = 0.4 * 70 + 0.6 * 170 = 130° (không gây đếm rep ảo).
      final m2 = analyzer.analyze(
        pose: _buildSyntheticPose(leftElbowDeg: 70.0),
        exerciseType: PoseExerciseType.pushup,
        timestamp: t0.add(const Duration(milliseconds: 33)),
      );
      expect(m2.elbowAngle, closeTo(130.0, 0.05));
      expect(m2.stage, 'UP');
      expect(m2.reps, 0);
    });

    test(
      'Push-up hysteresis: yêu cầu >= 2 frame liên tiếp < 85° mới xuống DOWN và > 155° mới +1 rep',
      () {
        // Dùng emaAlpha = 1.0 để kiểm chứng thuần khiết máy trạng thái hysteresis 2 frame.
        final analyzer = PoseAnalyzer(emaAlpha: 1.0);
        var clock = DateTime(2026, 12, 10, 10, 0, 0);

        PoseMetrics step(double elbowDeg, {double bodyDeg = 175.0}) {
          clock = clock.add(const Duration(milliseconds: 33));
          return analyzer.analyze(
            pose: _buildSyntheticPose(
              leftElbowDeg: elbowDeg,
              bodyLineDeg: bodyDeg,
            ),
            exerciseType: PoseExerciseType.pushup,
            timestamp: clock,
          );
        }

        // Bắt đầu ở tư thế thẳng tay UP.
        expect(step(170.0).stage, 'UP');

        // Chỉ 1 frame đơn lẻ < 85° rồi bật lên ngay -> nhiễu, KHÔNG được chuyển DOWN hay cộng rep!
        final singleDip = step(78.0);
        expect(singleDip.stage, 'UP');
        expect(singleDip.reps, 0);

        final bounceBack = step(170.0);
        expect(bounceBack.stage, 'UP');
        expect(bounceBack.reps, 0);

        // Xuống sâu < 85° ổn định trong 2 frame liên tiếp -> chuyển sang DOWN.
        expect(step(80.0).stage, 'UP'); // Frame 1 dưới ngưỡng
        final confirmedDown = step(75.0); // Frame 2 liên tiếp dưới ngưỡng
        expect(confirmedDown.stage, 'DOWN');
        expect(confirmedDown.reps, 0);

        // Đẩy lên nửa chừng (130°) -> chưa đủ > 155°, chưa cộng rep.
        final midPush = step(130.0);
        expect(midPush.reps, 0);

        // Đẩy thẳng tay > 155° -> chuyển sang UP và +1 rep!
        final completedRep = step(165.0);
        expect(completedRep.stage, 'UP');
        expect(completedRep.reps, 1);

        // Cảnh báo form khi lưng-hông bị võng (< 150°).
        final sagHip = step(165.0, bodyDeg: 135.0);
        expect(sagHip.isGoodForm, isFalse);
      },
    );

    test(
      'Chọn đúng bên cơ thể có likelihood cao hơn, loại khớp < 0.5 và xuất đúng vector 9 đặc trưng [0..1]',
      () {
        final analyzer = PoseAnalyzer(emaAlpha: 1.0);
        // Bên phải có likelihood 0.96 > bên trái 0.30 (bị loại vì < 0.5).
        final pose = _buildSyntheticPose(
          leftElbowDeg: 60.0,
          rightElbowDeg: 144.0,
          horizonTiltDeg: 18.0,
          leftLikelihood: 0.30,
          rightLikelihood: 0.96,
        );

        final metrics = analyzer.analyze(
          pose: pose,
          exerciseType: PoseExerciseType.pushup,
          timestamp: DateTime(2026, 12, 10, 10, 0, 0),
        );

        expect(analyzer.preferLeftSide, isFalse);
        expect(metrics.elbowAngle, closeTo(144.0, 0.1));

        // Hợp đồng vector 9 đặc trưng:
        // [leftShoulder, rightShoulder, leftElbow, rightElbow, leftHip, rightHip, leftKnee, rightKnee, normalizedHorizonTilt]
        expect(metrics.normalizedAngles9.length, 9);
        for (final v in metrics.normalizedAngles9) {
          expect(v, inInclusiveRange(0.0, 1.0));
        }
        // Bên trái có likelihood < 0.5 nên bị bỏ qua -> 0.0; bên phải = 144 / 180 = 0.8; tilt = 18 / 90 = 0.2.
        expect(metrics.normalizedAngles9[2], closeTo(0.0, 1e-4));
        expect(metrics.normalizedAngles9[3], closeTo(144.0 / 180.0, 1e-3));
        expect(metrics.normalizedAngles9[8], closeTo(18.0 / 90.0, 1e-3));
      },
    );

    test(
      'Front Lever Hold Timer: cộng dồn chính xác khi thẳng tay, thẳng người, lệch ngang <= 15° và hỗ trợ reset()',
      () {
        final analyzer = PoseAnalyzer(
          emaAlpha: 0.4,
          formEvaluator: const PlaceholderFormEvaluator(),
        );
        var clock = DateTime(2026, 12, 10, 10, 0, 0);

        PoseMetrics step({
          required int deltaMs,
          double elbow = 172.0,
          double body = 174.0,
          double tilt = 6.0,
        }) {
          clock = clock.add(Duration(milliseconds: deltaMs));
          return analyzer.analyze(
            pose: _buildSyntheticPose(
              leftElbowDeg: elbow,
              bodyLineDeg: body,
              horizonTiltDeg: tilt,
            ),
            exerciseType: PoseExerciseType.frontLever,
            timestamp: clock,
          );
        }

        // Frame khởi tạo (dt = 0).
        final m0 = analyzer.analyze(
          pose: _buildSyntheticPose(
            leftElbowDeg: 172.0,
            bodyLineDeg: 174.0,
            horizonTiltDeg: 6.0,
          ),
          exerciseType: PoseExerciseType.frontLever,
          timestamp: clock,
        );
        expect(m0.stage, 'HOLD');
        expect(m0.holdDuration, Duration.zero);
        expect(m0.formStatus, 'Sẵn sàng nạp model AI');

        // Giữ chuẩn liên tiếp 3 frame x 400ms = 1200ms (00:01.2).
        step(deltaMs: 400);
        step(deltaMs: 400);
        final mHold = step(deltaMs: 400);
        expect(mHold.stage, 'HOLD');
        expect(mHold.holdDuration.inMilliseconds, 1200);
        expect(mHold.formattedHoldTime, '00:01.2');

        // Hông bị rơi nghiêng 45° (> 15°) -> dừng cộng dồn thời gian và chuyển về IDLE.
        step(deltaMs: 300, tilt: 45.0);
        final mBroken = step(deltaMs: 300, tilt: 45.0);
        expect(mBroken.stage, 'IDLE');
        expect(mBroken.isGoodForm, isFalse);
        final frozenMs = mBroken.holdDuration.inMilliseconds;

        // Tiếp tục sai form -> holdDuration giữ nguyên không tăng.
        final mStillBroken = step(deltaMs: 300, tilt: 45.0);
        expect(mStillBroken.holdDuration.inMilliseconds, frozenMs);

        // Kiểm tra reset() xóa sạch bộ đếm và EMA.
        analyzer.reset();
        expect(analyzer.reps, 0);
        expect(analyzer.holdDuration, Duration.zero);
        expect(analyzer.stage, 'IDLE');
      },
    );
  });
}
