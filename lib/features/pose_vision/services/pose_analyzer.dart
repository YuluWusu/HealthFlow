import 'dart:math' as math;
import 'dart:ui';

import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';

import '../models/pose_metrics.dart';
import 'form_evaluator.dart';

/// Bộ phân tích sinh cơ học thời gian thực từ kết quả [Pose] của Google ML Kit:
/// - Lọc làm mượt EMA (`alpha = 0.4`) cho toàn bộ góc khớp.
/// - Tự động chọn bên cơ thể (trái / phải) có độ tin cậy tổng cao hơn, loại khớp `< 0.5`.
/// - Đếm Rep Push-up với hysteresis chống nhiễu (`< 85°` tối thiểu 2 frame liên tiếp -> `> 155°`).
/// - Bấm giờ giữ chuẩn Front Lever (`elbow > 155°`, `bodyLine > 155°`, `horizonTilt <= 15°`).
class PoseAnalyzer {
  PoseAnalyzer({
    this.emaAlpha = 0.4,
    this.minLikelihood = 0.5,
    FormEvaluator? formEvaluator,
  }) : assert(emaAlpha > 0.0 && emaAlpha <= 1.0),
       _formEvaluator = formEvaluator ?? const PlaceholderFormEvaluator();

  final double emaAlpha;
  final double minLikelihood;
  final FormEvaluator _formEvaluator;

  static const double pushupDownThresholdDeg = 85.0;
  static const double pushupUpThresholdDeg = 155.0;
  static const int pushupRequiredDownFrames = 2;

  static const double frontLeverMinElbowDeg = 155.0;
  static const double frontLeverMinBodyLineDeg = 155.0;
  static const double frontLeverMaxHorizonTiltDeg = 15.0;

  int _reps = 0;
  Duration _holdDuration = Duration.zero;
  String _stage = 'IDLE';

  bool _hasEnteredDownPhase = false;
  int _consecutiveDownFrames = 0;
  DateTime? _lastFrameTimestamp;
  bool _preferLeftSide = true;

  // Bộ nhớ trạng thái EMA cho 8 góc khớp của vector đặc trưng + các góc chính.
  final Map<String, double> _emaState = <String, double>{};

  int get reps => _reps;
  Duration get holdDuration => _holdDuration;
  String get stage => _stage;
  bool get preferLeftSide => _preferLeftSide;

  /// Đặt lại toàn bộ bộ đếm Rep, Hold Timer, trạng thái hysteresis và bộ lọc EMA.
  void reset() {
    _reps = 0;
    _holdDuration = Duration.zero;
    _stage = 'IDLE';
    _hasEnteredDownPhase = false;
    _consecutiveDownFrames = 0;
    _lastFrameTimestamp = null;
    _emaState.clear();
  }

  /// Tính góc phẳng (độ, `0°..180°`) tại đỉnh [b] tạo bởi hai tia `b->a` và `b->c`.
  static double computeJointAngleDeg(Offset a, Offset b, Offset c) {
    final abX = a.dx - b.dx;
    final abY = a.dy - b.dy;
    final cbX = c.dx - b.dx;
    final cbY = c.dy - b.dy;

    final magAB = math.sqrt(abX * abX + abY * abY);
    final magCB = math.sqrt(cbX * cbX + cbY * cbY);
    if (magAB < 1e-6 || magCB < 1e-6) return 0.0;

    final cosTheta = ((abX * cbX + abY * cbY) / (magAB * magCB)).clamp(
      -1.0,
      1.0,
    );
    return math.acos(cosTheta) * 180.0 / math.pi;
  }

  /// Tính góc nghiêng trục Vai – Hông so với phương ngang (`0°..90°`).
  /// `0°` tương ứng cơ thể nằm ngang song song mặt đất, `90°` là đứng thẳng đứng.
  static double computeHorizonTiltDeg(Offset shoulder, Offset hip) {
    final dx = (hip.dx - shoulder.dx).abs();
    final dy = (hip.dy - shoulder.dy).abs();
    if (dx < 1e-6 && dy < 1e-6) return 0.0;
    return (math.atan2(dy, dx) * 180.0 / math.pi).clamp(0.0, 90.0);
  }

  double _smooth(String key, double? rawValue) {
    final previous = _emaState[key];
    if (rawValue == null || rawValue.isNaN || rawValue.isInfinite) {
      return previous ?? 0.0;
    }
    if (previous == null) {
      _emaState[key] = rawValue;
      return rawValue;
    }
    final next = emaAlpha * rawValue + (1.0 - emaAlpha) * previous;
    _emaState[key] = next;
    return next;
  }

  PoseLandmark? _validLandmark(Pose pose, PoseLandmarkType type) {
    final lm = pose.landmarks[type];
    if (lm == null || lm.likelihood < minLikelihood) return null;
    return lm;
  }

  double? _angleFromTypes(
    Pose pose,
    PoseLandmarkType aType,
    PoseLandmarkType bType,
    PoseLandmarkType cType,
  ) {
    final a = _validLandmark(pose, aType);
    final b = _validLandmark(pose, bType);
    final c = _validLandmark(pose, cType);
    if (a == null || b == null || c == null) return null;
    return computeJointAngleDeg(
      Offset(a.x, a.y),
      Offset(b.x, b.y),
      Offset(c.x, c.y),
    );
  }

  double? _horizonTiltForSide(Pose pose, {required bool left}) {
    final shoulder = _validLandmark(
      pose,
      left ? PoseLandmarkType.leftShoulder : PoseLandmarkType.rightShoulder,
    );
    final hip = _validLandmark(
      pose,
      left ? PoseLandmarkType.leftHip : PoseLandmarkType.rightHip,
    );
    if (shoulder == null || hip == null) return null;
    return computeHorizonTiltDeg(
      Offset(shoulder.x, shoulder.y),
      Offset(hip.x, hip.y),
    );
  }

  double _sideLikelihoodSum(Pose pose, {required bool left}) {
    final types = left
        ? const <PoseLandmarkType>[
            PoseLandmarkType.leftShoulder,
            PoseLandmarkType.leftElbow,
            PoseLandmarkType.leftWrist,
            PoseLandmarkType.leftHip,
            PoseLandmarkType.leftKnee,
            PoseLandmarkType.leftAnkle,
          ]
        : const <PoseLandmarkType>[
            PoseLandmarkType.rightShoulder,
            PoseLandmarkType.rightElbow,
            PoseLandmarkType.rightWrist,
            PoseLandmarkType.rightHip,
            PoseLandmarkType.rightKnee,
            PoseLandmarkType.rightAnkle,
          ];
    var total = 0.0;
    for (final t in types) {
      total += pose.landmarks[t]?.likelihood ?? 0.0;
    }
    return total;
  }

  /// Phân tích khung hình hiện tại và trả về bản chụp [PoseMetrics] bất biến.
  PoseMetrics analyze({
    required Pose? pose,
    required PoseExerciseType exerciseType,
    DateTime? timestamp,
    double fps = 0.0,
  }) {
    final now = timestamp ?? DateTime.now();
    final dt = _computeFrameDelta(now);

    if (pose == null || pose.landmarks.isEmpty) {
      if (exerciseType == PoseExerciseType.frontLever && _stage == 'HOLD') {
        _stage = 'IDLE';
      }
      return PoseMetrics(
        reps: _reps,
        holdDuration: _holdDuration,
        stage: _stage,
        elbowAngle: _emaState['activeElbow'] ?? 0.0,
        bodyLineAngle: _emaState['activeBodyLine'] ?? 0.0,
        horizonTiltAngle: _emaState['horizonTilt'] ?? 0.0,
        normalizedAngles9: _currentNormalizedAngles9(),
        formStatus: 'Không thấy người tập — hãy lùi xa camera',
        isGoodForm: false,
        fps: fps,
      );
    }

    // 1. Tính & làm mượt EMA cho 8 góc khớp chuẩn hóa của cả 2 bên cơ thể.
    final rawLeftShoulder = _angleFromTypes(
      pose,
      PoseLandmarkType.leftElbow,
      PoseLandmarkType.leftShoulder,
      PoseLandmarkType.leftHip,
    );
    final rawRightShoulder = _angleFromTypes(
      pose,
      PoseLandmarkType.rightElbow,
      PoseLandmarkType.rightShoulder,
      PoseLandmarkType.rightHip,
    );
    final rawLeftElbow = _angleFromTypes(
      pose,
      PoseLandmarkType.leftShoulder,
      PoseLandmarkType.leftElbow,
      PoseLandmarkType.leftWrist,
    );
    final rawRightElbow = _angleFromTypes(
      pose,
      PoseLandmarkType.rightShoulder,
      PoseLandmarkType.rightElbow,
      PoseLandmarkType.rightWrist,
    );
    final rawLeftHip = _angleFromTypes(
      pose,
      PoseLandmarkType.leftShoulder,
      PoseLandmarkType.leftHip,
      PoseLandmarkType.leftKnee,
    );
    final rawRightHip = _angleFromTypes(
      pose,
      PoseLandmarkType.rightShoulder,
      PoseLandmarkType.rightHip,
      PoseLandmarkType.rightKnee,
    );
    final rawLeftKnee = _angleFromTypes(
      pose,
      PoseLandmarkType.leftHip,
      PoseLandmarkType.leftKnee,
      PoseLandmarkType.leftAnkle,
    );
    final rawRightKnee = _angleFromTypes(
      pose,
      PoseLandmarkType.rightHip,
      PoseLandmarkType.rightKnee,
      PoseLandmarkType.rightAnkle,
    );

    final leftShoulder = _smooth('leftShoulder', rawLeftShoulder);
    final rightShoulder = _smooth('rightShoulder', rawRightShoulder);
    final leftElbow = _smooth('leftElbow', rawLeftElbow);
    final rightElbow = _smooth('rightElbow', rawRightElbow);
    final leftHip = _smooth('leftHip', rawLeftHip);
    final rightHip = _smooth('rightHip', rawRightHip);
    final leftKnee = _smooth('leftKnee', rawLeftKnee);
    final rightKnee = _smooth('rightKnee', rawRightKnee);

    // 2. Chọn bên cơ thể có tổng likelihood cao hơn để đo góc sinh cơ học chính.
    final leftScore = _sideLikelihoodSum(pose, left: true);
    final rightScore = _sideLikelihoodSum(pose, left: false);
    final useLeft = leftScore >= rightScore;
    _preferLeftSide = useLeft;

    final rawPrimaryElbow = useLeft ? rawLeftElbow : rawRightElbow;
    // Góc đường thẳng thân người: Vai – Hông – Cổ chân (fallback sang Đầu gối nếu khuất Cổ chân).
    final rawPrimaryBodyLine = useLeft
        ? (_angleFromTypes(
                pose,
                PoseLandmarkType.leftShoulder,
                PoseLandmarkType.leftHip,
                PoseLandmarkType.leftAnkle,
              ) ??
              rawLeftHip)
        : (_angleFromTypes(
                pose,
                PoseLandmarkType.rightShoulder,
                PoseLandmarkType.rightHip,
                PoseLandmarkType.rightAnkle,
              ) ??
              rawRightHip);
    final rawPrimaryHorizon =
        _horizonTiltForSide(pose, left: useLeft) ??
        _horizonTiltForSide(pose, left: !useLeft);

    final hasValidElbow = rawPrimaryElbow != null;
    final hasValidBody = rawPrimaryBodyLine != null;
    final hasValidHorizon = rawPrimaryHorizon != null;

    final elbowAngle = _smooth('activeElbow', rawPrimaryElbow);
    final bodyLineAngle = _smooth('activeBodyLine', rawPrimaryBodyLine);
    final horizonTiltAngle = _smooth('horizonTilt', rawPrimaryHorizon);

    // 3. Đóng gói hợp đồng vector 9 đặc trưng chuẩn hóa [0..1].
    final features9 = List<double>.unmodifiable(<double>[
      (leftShoulder / 180.0).clamp(0.0, 1.0),
      (rightShoulder / 180.0).clamp(0.0, 1.0),
      (leftElbow / 180.0).clamp(0.0, 1.0),
      (rightElbow / 180.0).clamp(0.0, 1.0),
      (leftHip / 180.0).clamp(0.0, 1.0),
      (rightHip / 180.0).clamp(0.0, 1.0),
      (leftKnee / 180.0).clamp(0.0, 1.0),
      (rightKnee / 180.0).clamp(0.0, 1.0),
      (horizonTiltAngle / 90.0).clamp(0.0, 1.0),
    ]);

    final modelFeedback = _formEvaluator.evaluate(exerciseType, features9);

    if (!hasValidElbow && !hasValidHorizon) {
      return PoseMetrics(
        reps: _reps,
        holdDuration: _holdDuration,
        stage: _stage,
        elbowAngle: elbowAngle,
        bodyLineAngle: bodyLineAngle,
        horizonTiltAngle: horizonTiltAngle,
        normalizedAngles9: features9,
        formStatus: 'Đặt camera ngang thân người để thấy rõ Vai - Khuỷu - Hông',
        isGoodForm: false,
        fps: fps,
      );
    }

    // 4. Thực thi máy trạng thái theo từng bài tập.
    switch (exerciseType) {
      case PoseExerciseType.pushup:
        return _evaluatePushup(
          elbowAngle: elbowAngle,
          bodyLineAngle: bodyLineAngle,
          horizonTiltAngle: horizonTiltAngle,
          hasValidElbow: hasValidElbow,
          hasValidBody: hasValidBody,
          features9: features9,
          modelFeedback: modelFeedback,
          fps: fps,
        );
      case PoseExerciseType.frontLever:
        return _evaluateFrontLever(
          elbowAngle: elbowAngle,
          bodyLineAngle: bodyLineAngle,
          horizonTiltAngle: horizonTiltAngle,
          hasValidElbow: hasValidElbow,
          hasValidBody: hasValidBody,
          hasValidHorizon: hasValidHorizon,
          dt: dt,
          features9: features9,
          modelFeedback: modelFeedback,
          fps: fps,
        );
    }
  }

  Duration _computeFrameDelta(DateTime now) {
    final prev = _lastFrameTimestamp;
    _lastFrameTimestamp = now;
    if (prev == null) return Duration.zero;
    final diffMs = now.difference(prev).inMilliseconds;
    if (diffMs <= 0) return Duration.zero;
    // Chặn bước nhảy lớn (> 500ms) khi app vừa resume hoặc treo tạm thời.
    return Duration(milliseconds: diffMs.clamp(0, 500));
  }

  List<double> _currentNormalizedAngles9() {
    return List<double>.unmodifiable(<double>[
      ((_emaState['leftShoulder'] ?? 0.0) / 180.0).clamp(0.0, 1.0),
      ((_emaState['rightShoulder'] ?? 0.0) / 180.0).clamp(0.0, 1.0),
      ((_emaState['leftElbow'] ?? 0.0) / 180.0).clamp(0.0, 1.0),
      ((_emaState['rightElbow'] ?? 0.0) / 180.0).clamp(0.0, 1.0),
      ((_emaState['leftHip'] ?? 0.0) / 180.0).clamp(0.0, 1.0),
      ((_emaState['rightHip'] ?? 0.0) / 180.0).clamp(0.0, 1.0),
      ((_emaState['leftKnee'] ?? 0.0) / 180.0).clamp(0.0, 1.0),
      ((_emaState['rightKnee'] ?? 0.0) / 180.0).clamp(0.0, 1.0),
      ((_emaState['horizonTilt'] ?? 0.0) / 90.0).clamp(0.0, 1.0),
    ]);
  }

  PoseMetrics _evaluatePushup({
    required double elbowAngle,
    required double bodyLineAngle,
    required double horizonTiltAngle,
    required bool hasValidElbow,
    required bool hasValidBody,
    required List<double> features9,
    required FormFeedback modelFeedback,
    required double fps,
  }) {
    if (hasValidElbow) {
      if (elbowAngle < pushupDownThresholdDeg) {
        _consecutiveDownFrames += 1;
        if (_consecutiveDownFrames >= pushupRequiredDownFrames) {
          _hasEnteredDownPhase = true;
          _stage = 'DOWN';
        }
      } else {
        _consecutiveDownFrames = 0;
        if (elbowAngle > pushupUpThresholdDeg) {
          if (_hasEnteredDownPhase) {
            _reps += 1;
            _hasEnteredDownPhase = false;
          }
          _stage = 'UP';
        } else if (_stage == 'IDLE') {
          _stage = 'UP';
        }
      }
    }

    var isGoodForm = modelFeedback.isGoodForm;
    var status = modelFeedback.status;

    if (hasValidBody && bodyLineAngle < 150.0) {
      isGoodForm = false;
      status = 'võng/nhô hông (${bodyLineAngle.round()}°) — siết chặt bụng';
    } else if (modelFeedback is! PlaceholderFormEvaluator &&
        !modelFeedback.isGoodForm) {
      isGoodForm = false;
      status = modelFeedback.status;
    }

    return PoseMetrics(
      reps: _reps,
      holdDuration: _holdDuration,
      stage: _stage,
      elbowAngle: elbowAngle,
      bodyLineAngle: bodyLineAngle,
      horizonTiltAngle: horizonTiltAngle,
      normalizedAngles9: features9,
      formStatus: status,
      isGoodForm: isGoodForm,
      fps: fps,
    );
  }

  PoseMetrics _evaluateFrontLever({
    required double elbowAngle,
    required double bodyLineAngle,
    required double horizonTiltAngle,
    required bool hasValidElbow,
    required bool hasValidBody,
    required bool hasValidHorizon,
    required Duration dt,
    required List<double> features9,
    required FormFeedback modelFeedback,
    required double fps,
  }) {
    final straightArms = hasValidElbow && elbowAngle > frontLeverMinElbowDeg;
    final straightBody = hasValidBody && bodyLineAngle > frontLeverMinBodyLineDeg;
    final horizontalHold =
        hasValidHorizon && horizonTiltAngle <= frontLeverMaxHorizonTiltDeg;

    final isHoldingClean = straightArms && straightBody && horizontalHold;

    String status;
    bool isGoodForm;

    if (isHoldingClean) {
      _stage = 'HOLD';
      _holdDuration += dt;
      isGoodForm = modelFeedback.isGoodForm;
      status = modelFeedback.status;
    } else {
      _stage = 'IDLE';
      isGoodForm = false;
      if (!horizontalHold) {
        status =
            'Giữ trục Vai-Hông song song sàn (lệch ${horizonTiltAngle.toStringAsFixed(0)}° > 15°)';
      } else if (!straightArms) {
        status = 'Khóa thẳng khuỷu tay (> 155°)';
      } else {
        status = 'Duỗi thẳng lưng - hông - chân (> 155°)';
      }
    }

    return PoseMetrics(
      reps: _reps,
      holdDuration: _holdDuration,
      stage: _stage,
      elbowAngle: elbowAngle,
      bodyLineAngle: bodyLineAngle,
      horizonTiltAngle: horizonTiltAngle,
      normalizedAngles9: features9,
      formStatus: status,
      isGoodForm: isGoodForm,
      fps: fps,
    );
  }
}
