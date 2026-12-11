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
      'Port 1-1 extractFeatures12 khớp Python: 8 góc [0..1] + 4 độ dốc Y [-1..1] và fallback bên khuất',
      () {
        final analyzer = PoseAnalyzer(emaAlpha: 1.0);
        // Bên phải có likelihood 0.96 > bên trái 0.30 (bên trái bị khuất -> kế thừa góc bên phải).
        final pose = _buildSyntheticPose(
          leftElbowDeg: 60.0,
          rightElbowDeg: 144.0,
          bodyLineDeg: 180.0,
          horizonTiltDeg: 30.0,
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

        // Hợp đồng 12 đặc trưng:
        // [0..7]: elbowL, elbowR, shoulderL, shoulderR, hipL(sh-hip-ankle), hipR, kneeL, kneeR
        // [8..11]: torso_tilt_sin, leg_tilt_sin, body_tilt_sin, hip_sag_ratio
        expect(metrics.features12.length, 12);
        for (var i = 0; i < 8; i++) {
          expect(metrics.features12[i], inInclusiveRange(0.0, 1.0));
        }
        for (var i = 8; i < 12; i++) {
          expect(metrics.features12[i], inInclusiveRange(-1.0, 1.0));
        }

        // Bên trái bị khuất (< 0.5) nên kế thừa góc bên phải = 144/180 = 0.8 (không bị về 0°).
        expect(metrics.features12[0], closeTo(144.0 / 180.0, 1e-3));
        expect(metrics.features12[1], closeTo(144.0 / 180.0, 1e-3));
        // Hip angle = 180/180 = 1.0.
        expect(metrics.features12[4], closeTo(1.0, 1e-3));
        expect(metrics.features12[5], closeTo(1.0, 1e-3));
        // horizonTilt = +30° -> sin(30°) = 0.5 (>0 vì chân/hông nằm thấp hơn vai trên trục Y hướng xuống).
        expect(metrics.features12[8], closeTo(0.5, 1e-3));
        expect(metrics.features12[9], closeTo(0.5, 1e-3));
        expect(metrics.features12[10], closeTo(0.5, 1e-3));
        // Với tỉ lệ torso = 100, leg = 200 thẳng hàng nghiêng +30° -> hip cao hơn trung điểm (sh, ankle) đúng -25/300 = -1/12.
        expect(metrics.features12[11], closeTo(-1.0 / 12.0, 1e-3));

        // Kiểm chứng dấu đặc trưng theo đúng `pose_features.py`:
        // Khi chân nâng cao hơn hông (ankle.y < hip.y) -> leg_tilt_sin < 0.
        final highLegsPose = _buildSyntheticPose(
          leftElbowDeg: 175.0,
          rightElbowDeg: 175.0,
          bodyLineDeg: 135.0,
          horizonTiltDeg: 0.0,
          leftLikelihood: 0.95,
          rightLikelihood: 0.95,
        );
        final highLegsFeatures = PoseAnalyzer.extractFeatures12(highLegsPose);
        // Lưu ý trong _buildSyntheticPose, bodyLineDeg = 135 xoay hướng lên trên (dy âm ở Y-down).
        expect(highLegsFeatures[9], lessThan(0.0));
      },
    );

    test(
      'Front Lever Hold Timer (PlaceholderFormEvaluator): cộng dồn khi chuẩn & dừng khi lệch góc + reset()',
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

  group('TfliteFrontLeverEvaluator — 5 Nhãn, Softmax, Cửa sổ 5 frame & Tích hợp', () {
    test('Ánh xạ chính xác thứ tự 5 nhãn labels.csv (0..4) và chuẩn hóa logits qua Softmax', () async {
      final expectedVi = <String>[
        'Chuẩn form',
        'Chân cao',
        'Chân thấp',
        'Cong tay',
        'Không gồng bụng',
      ];

      for (var targetIdx = 0; targetIdx < 5; targetIdx++) {
        final logits = List<double>.filled(5, -3.0);
        logits[targetIdx] = 3.0; // Logit thô chưa qua Softmax

        final evaluator = TfliteFrontLeverEvaluator(
          smoothingWindow: 5,
          customPredictor: (_) => logits,
        );

        final res = evaluator.evaluate(
          PoseExerciseType.frontLever,
          List<double>.filled(12, 0.5),
        );
        expect(res.status, expectedVi[targetIdx]);
        expect(res.isGoodForm, targetIdx == 0);
        expect(res.confidence, greaterThan(0.95));
        await evaluator.close();
      }
    });

    test('Làm mượt trượt 5 frame chống nhấp nháy nhãn và xóa sạch khi reset()', () async {
      var callIdx = 0;
      // 4 frame đầu: Chuẩn form (0.92), frame thứ 5 bị nhiễu sang Chân thấp (0.80) -> trung bình vẫn giữ Chuẩn form!
      final sequence = <List<double>>[
        [0.92, 0.02, 0.02, 0.02, 0.02],
        [0.92, 0.02, 0.02, 0.02, 0.02],
        [0.92, 0.02, 0.02, 0.02, 0.02],
        [0.92, 0.02, 0.02, 0.02, 0.02],
        [0.05, 0.05, 0.80, 0.05, 0.05], // Nhiễu 1 frame lẻ
      ];

      final evaluator = TfliteFrontLeverEvaluator(
        smoothingWindow: 5,
        customPredictor: (_) {
          final v = sequence[callIdx.clamp(0, sequence.length - 1)];
          callIdx += 1;
          return v;
        },
      );

      final dummy12 = List<double>.filled(12, 0.5);
      for (var i = 0; i < 4; i++) {
        final f = evaluator.evaluate(PoseExerciseType.frontLever, dummy12);
        expect(f.status, 'Chuẩn form');
        expect(f.isGoodForm, isTrue);
      }

      // Frame thứ 5 có nhiễu mạnh Chân thấp, nhưng trung bình 5 frame của lớp 0 là (0.92*4 + 0.05)/5 = 0.746 > lớp 2 (0.176).
      final smoothed = evaluator.evaluate(PoseExerciseType.frontLever, dummy12);
      expect(smoothed.status, 'Chuẩn form');
      expect(smoothed.isGoodForm, isTrue);
      expect(smoothed.confidence, closeTo(0.746, 0.01));

      // Khi gọi reset() rồi chuyển sang dự đoán Chân thấp -> phản hồi ngay lập tức, không còn dư âm bộ đệm cũ.
      evaluator.reset();
      callIdx = 4; // Trỏ thẳng tới vector Chân thấp [0.05, 0.05, 0.80, 0.05, 0.05]
      final afterReset = evaluator.evaluate(PoseExerciseType.frontLever, dummy12);
      expect(afterReset.status, 'Chân thấp');
      expect(afterReset.isGoodForm, isFalse);
      expect(afterReset.confidence, closeTo(0.80, 0.01));

      await evaluator.close();
    });

    test('PoseAnalyzer tích hợp TfliteFrontLeverEvaluator chỉ cộng Hold Timer khi Chuẩn form & conf >= 0.55', () async {
      var probs = <double>[0.90, 0.03, 0.03, 0.02, 0.02];
      final evaluator = TfliteFrontLeverEvaluator(
        smoothingWindow: 1,
        customPredictor: (_) => probs,
      );
      final analyzer = PoseAnalyzer(formEvaluator: evaluator);
      var clock = DateTime(2026, 12, 11, 1, 0, 0);

      PoseMetrics step(int deltaMs) {
        clock = clock.add(Duration(milliseconds: deltaMs));
        return analyzer.analyze(
          pose: _buildSyntheticPose(
            leftElbowDeg: 175.0,
            bodyLineDeg: 175.0,
            horizonTiltDeg: 3.0,
          ),
          exerciseType: PoseExerciseType.frontLever,
          timestamp: clock,
        );
      }

      // Frame 0: khởi tạo
      final f0 = step(0);
      expect(f0.stage, 'HOLD');
      expect(f0.formStatus, 'Chuẩn form');
      expect(f0.formattedFormBadge, 'Chuẩn form • 90%');

      // Frame 1 (+400ms): Chuẩn form 90% -> cộng dồn holdDuration.
      final f1 = step(400);
      expect(f1.holdDuration.inMilliseconds, 400);
      expect(f1.isGoodForm, isTrue);

      // Ngưỡng tin cậy < 0.55 (dù Chuẩn form thắng argmax = 0.45) -> không cộng thêm giờ!
      probs = <double>[0.45, 0.25, 0.15, 0.10, 0.05];
      final fLowConf = step(300);
      expect(fLowConf.isGoodForm, isFalse);
      expect(fLowConf.stage, 'IDLE');
      expect(fLowConf.holdDuration.inMilliseconds, 400);

      // Lỗi kỹ thuật "Chân thấp" 85% -> không cộng giờ & badge hiển thị "Chân thấp • 85%".
      probs = <double>[0.05, 0.04, 0.85, 0.03, 0.03];
      final fBadForm = step(300);
      expect(fBadForm.formStatus, 'Chân thấp');
      expect(fBadForm.formattedFormBadge, 'Chân thấp • 85%');
      expect(fBadForm.isGoodForm, isFalse);
      expect(fBadForm.holdDuration.inMilliseconds, 400);

      await evaluator.close();
    });

    test('Fallback an toàn khi chạy trên môi trường test không có native .so/.dll và close() không lỗi', () async {
      final evaluator = TfliteFrontLeverEvaluator(smoothingWindow: 1);
      final loaded = await evaluator.loadModel();
      // Trên máy tính chạy flutter test (headless), loadModel() bắt ngoại lệ an toàn -> false hoặc true mà không crash.
      expect(loaded, isA<bool>());

      // Trạng thái fallback vẫn phân loại chính xác dựa trên 12 đặc trưng.
      final bentArms12 = List<double>.filled(12, 0.0);
      bentArms12[0] = 90.0 / 180.0;
      bentArms12[1] = 90.0 / 180.0;
      bentArms12[4] = 1.0;
      bentArms12[5] = 1.0;

      final resBent = evaluator.evaluate(PoseExerciseType.frontLever, bentArms12);
      expect(resBent.status, 'Cong tay');
      expect(resBent.isGoodForm, isFalse);

      final good12 = List<double>.filled(12, 0.0);
      good12[0] = 175.0 / 180.0;
      good12[1] = 175.0 / 180.0;
      good12[4] = 176.0 / 180.0;
      good12[5] = 176.0 / 180.0;

      final resGood = evaluator.evaluate(PoseExerciseType.frontLever, good12);
      expect(resGood.status, 'Chuẩn form');
      expect(resGood.isGoodForm, isTrue);

      await evaluator.close();
      expect(evaluator.isModelLoaded, isFalse);
    });
  });
}
