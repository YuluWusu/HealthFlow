import 'dart:math' as math;
import 'dart:ui';

import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';

import '../models/pose_metrics.dart';
import 'form_evaluator.dart';

/// Bộ phân tích sinh cơ học thời gian thực từ kết quả [Pose] của Google ML Kit:
/// - Port 1-1 hàm trích xuất 12 đặc trưng (`features12`) từ `scripts/pose_features.py`.
/// - Lọc làm mượt EMA (`alpha = 0.4`) cho các góc khớp hiển thị trên HUD & khung xương.
/// - Tự động chọn bên cơ thể (trái / phải) có độ tin cậy tổng cao hơn, loại khớp `< 0.5`.
/// - Đếm Rep Push-up với hysteresis chống nhiễu (`< 85°` tối thiểu 2 frame liên tiếp -> `> 155°`).
/// - Bấm giờ giữ chuẩn Front Lever dựa trên kết quả phân loại của [FormEvaluator] (TFLite 5 nhãn).
class PoseAnalyzer {
  PoseAnalyzer({
    this.emaAlpha = 0.4,
    this.minLikelihood = 0.5,
    FormEvaluator? formEvaluator,
  }) : assert(emaAlpha > 0.0 && emaAlpha <= 1.0),
       _formEvaluator = formEvaluator ?? const PlaceholderFormEvaluator();

  final double emaAlpha;
  final double minLikelihood;
  FormEvaluator _formEvaluator;

  FormEvaluator get formEvaluator => _formEvaluator;

  void setFormEvaluator(FormEvaluator evaluator) {
    _formEvaluator = evaluator;
  }

  static const double pushupDownThresholdDeg = 85.0;
  static const double pushupUpThresholdDeg = 155.0;
  static const int pushupRequiredDownFrames = 2;

  static const double squatDownThresholdDeg = 95.0;
  static const double squatUpThresholdDeg = 160.0;
  static const double squatAttemptDeg = 140.0;
  static const int squatRequiredDownFrames = 2;

  static const double pullupUpThresholdDeg = 75.0;
  static const double pullupDownThresholdDeg = 155.0;
  static const int pullupRequiredUpFrames = 2;

  static const double plankMinBodyLineDeg = 155.0;
  static const double plankMaxHorizonTiltDeg = 28.0;

  static const double frontLeverMinElbowDeg = 155.0;
  static const double frontLeverMinBodyLineDeg = 155.0;
  static const double frontLeverMaxHorizonTiltDeg = 15.0;
  static const double frontLeverMinConfidence = 0.55;

  int _reps = 0;
  Duration _holdDuration = Duration.zero;
  String _stage = 'IDLE';

  bool _hasEnteredDownPhase = false;
  int _consecutiveDownFrames = 0;
  DateTime? _lastFrameTimestamp;
  bool _preferLeftSide = true;

  // Trạng thái cho Squat & Pull-up.
  double _squatMinKneeDeg = 180.0;
  DateTime? _shallowSquatWarningUntil;
  bool _hasReachedPullPeak = false;
  int _pullConsecutiveUpFrames = 0;
  bool _pullLeftPeak = false;
  double _pullMaxElbowSincePeak = 0.0;
  DateTime? _halfRepWarningUntil;

  // Bộ nhớ trạng thái EMA cho các góc hiển thị trên HUD & khung xương.
  final Map<String, double> _emaState = <String, double>{};

  int get reps => _reps;
  Duration get holdDuration => _holdDuration;
  String get stage => _stage;
  bool get preferLeftSide => _preferLeftSide;

  /// Đặt lại toàn bộ bộ đếm Rep, Hold Timer, trạng thái hysteresis, EMA và bộ đệm Evaluator.
  void reset() {
    _reps = 0;
    _holdDuration = Duration.zero;
    _stage = 'IDLE';
    _hasEnteredDownPhase = false;
    _consecutiveDownFrames = 0;
    _squatMinKneeDeg = 180.0;
    _shallowSquatWarningUntil = null;
    _hasReachedPullPeak = false;
    _pullConsecutiveUpFrames = 0;
    _pullLeftPeak = false;
    _pullMaxElbowSincePeak = 0.0;
    _halfRepWarningUntil = null;
    _lastFrameTimestamp = null;
    _emaState.clear();
    _formEvaluator.reset();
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

  /// Port 1-1 `calc_angle(a, b, c)` trong `scripts/pose_features.py`:
  /// trả về góc chuẩn hóa trong `[0.0, 1.0]` (`angle_deg / 180.0`).
  static double calcNormalizedAngle(Offset a, Offset b, Offset c) {
    final baX = a.dx - b.dx;
    final baY = a.dy - b.dy;
    final bcX = c.dx - b.dx;
    final bcY = c.dy - b.dy;

    final normBa = math.sqrt(baX * baX + baY * baY);
    final normBc = math.sqrt(bcX * bcX + bcY * bcY);
    final cosVal =
        ((baX * bcX + baY * bcY) / (normBa * normBc + 1e-6)).clamp(-1.0, 1.0);
    return (math.acos(cosVal) / math.pi).clamp(0.0, 1.0);
  }

  /// Tính góc nghiêng trục Vai – Hông so với phương ngang (`0°..90°`).
  /// `0°` tương ứng cơ thể nằm ngang song song mặt đất, `90°` là đứng thẳng đứng.
  static double computeHorizonTiltDeg(Offset shoulder, Offset hip) {
    final dx = (hip.dx - shoulder.dx).abs();
    final dy = (hip.dy - shoulder.dy).abs();
    if (dx < 1e-6 && dy < 1e-6) return 0.0;
    return (math.atan2(dy, dx) * 180.0 / math.pi).clamp(0.0, 90.0);
  }

  /// Port 1-1 `features_from_xy(xy)` trong `scripts/pose_features.py` (12 đặc trưng):
  /// - `[0..7]`: `[elbowL, elbowR, shoulderL, shoulderR, hipL(sh-hip-ankle), hipR, kneeL, kneeR]` `[0..1]`
  /// - `[8..11]`: `[torso_tilt_sin, leg_tilt_sin, body_tilt_sin, hip_sag_ratio]` có dấu theo trục Y hướng xuống `[-1..1]`
  static List<double> extractFeatures12(
    Pose pose, {
    double minLikelihood = 0.5,
  }) {
    Offset? pointIfConfident(PoseLandmarkType type, bool requireConfident) {
      final lm = pose.landmarks[type];
      if (lm == null) return null;
      if (requireConfident && lm.likelihood < minLikelihood) return null;
      return Offset(lm.x, lm.y);
    }

    double? angleFor(
      PoseLandmarkType a,
      PoseLandmarkType b,
      PoseLandmarkType c, {
      required bool requireConfident,
    }) {
      final pa = pointIfConfident(a, requireConfident);
      final pb = pointIfConfident(b, requireConfident);
      final pc = pointIfConfident(c, requireConfident);
      if (pa == null || pb == null || pc == null) return null;
      return calcNormalizedAngle(pa, pb, pc);
    }

    (double, double) resolvePair(
      PoseLandmarkType la,
      PoseLandmarkType lb,
      PoseLandmarkType lc,
      PoseLandmarkType ra,
      PoseLandmarkType rb,
      PoseLandmarkType rc,
    ) {
      final leftConf = angleFor(la, lb, lc, requireConfident: true);
      final rightConf = angleFor(ra, rb, rc, requireConfident: true);
      if (leftConf != null && rightConf != null) {
        return (leftConf, rightConf);
      }
      if (leftConf != null) {
        return (leftConf, leftConf);
      }
      if (rightConf != null) {
        return (rightConf, rightConf);
      }
      final leftRaw = angleFor(la, lb, lc, requireConfident: false) ?? 0.0;
      final rightRaw = angleFor(ra, rb, rc, requireConfident: false) ?? 0.0;
      return (leftRaw, rightRaw);
    }

    final (elbowL, elbowR) = resolvePair(
      PoseLandmarkType.leftShoulder,
      PoseLandmarkType.leftElbow,
      PoseLandmarkType.leftWrist,
      PoseLandmarkType.rightShoulder,
      PoseLandmarkType.rightElbow,
      PoseLandmarkType.rightWrist,
    );
    final (shoulderL, shoulderR) = resolvePair(
      PoseLandmarkType.leftElbow,
      PoseLandmarkType.leftShoulder,
      PoseLandmarkType.leftHip,
      PoseLandmarkType.rightElbow,
      PoseLandmarkType.rightShoulder,
      PoseLandmarkType.rightHip,
    );
    final (hipL, hipR) = resolvePair(
      PoseLandmarkType.leftShoulder,
      PoseLandmarkType.leftHip,
      PoseLandmarkType.leftAnkle,
      PoseLandmarkType.rightShoulder,
      PoseLandmarkType.rightHip,
      PoseLandmarkType.rightAnkle,
    );
    final (kneeL, kneeR) = resolvePair(
      PoseLandmarkType.leftHip,
      PoseLandmarkType.leftKnee,
      PoseLandmarkType.leftAnkle,
      PoseLandmarkType.rightHip,
      PoseLandmarkType.rightKnee,
      PoseLandmarkType.rightAnkle,
    );

    Offset? midpointFor(PoseLandmarkType leftType, PoseLandmarkType rightType) {
      final lConf = pointIfConfident(leftType, true);
      final rConf = pointIfConfident(rightType, true);
      if (lConf != null && rConf != null) {
        return Offset((lConf.dx + rConf.dx) / 2.0, (lConf.dy + rConf.dy) / 2.0);
      }
      if (lConf != null) return lConf;
      if (rConf != null) return rConf;

      final lRaw = pointIfConfident(leftType, false);
      final rRaw = pointIfConfident(rightType, false);
      if (lRaw != null && rRaw != null) {
        return Offset((lRaw.dx + rRaw.dx) / 2.0, (lRaw.dy + rRaw.dy) / 2.0);
      }
      return lRaw ?? rRaw;
    }

    final sh = midpointFor(
      PoseLandmarkType.leftShoulder,
      PoseLandmarkType.rightShoulder,
    );
    final hip = midpointFor(
      PoseLandmarkType.leftHip,
      PoseLandmarkType.rightHip,
    );
    final ankle = midpointFor(
      PoseLandmarkType.leftAnkle,
      PoseLandmarkType.rightAnkle,
    );

    var torsoTiltSin = 0.0;
    var legTiltSin = 0.0;
    var bodyTiltSin = 0.0;
    var hipSagRatio = 0.0;

    if (sh != null && hip != null && ankle != null) {
      final torsoLen = (hip - sh).distance + 1e-6;
      final legLen = (ankle - hip).distance + 1e-6;
      final bodyLen = (ankle - sh).distance + 1e-6;

      torsoTiltSin = ((hip.dy - sh.dy) / torsoLen).clamp(-1.0, 1.0);
      legTiltSin = ((ankle.dy - hip.dy) / legLen).clamp(-1.0, 1.0);
      bodyTiltSin = ((ankle.dy - sh.dy) / bodyLen).clamp(-1.0, 1.0);
      hipSagRatio = ((hip.dy - (sh.dy + ankle.dy) / 2.0) / bodyLen).clamp(
        -1.0,
        1.0,
      );
    }

    return List<double>.unmodifiable(<double>[
      elbowL,
      elbowR,
      shoulderL,
      shoulderR,
      hipL,
      hipR,
      kneeL,
      kneeR,
      torsoTiltSin,
      legTiltSin,
      bodyTiltSin,
      hipSagRatio,
    ]);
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
      if (exerciseType.isHoldBased && _stage == 'HOLD') {
        _stage = 'IDLE';
      }
      return PoseMetrics(
        reps: _reps,
        holdDuration: _holdDuration,
        stage: _stage,
        elbowAngle: _emaState['activeElbow'] ?? 0.0,
        bodyLineAngle: _emaState['activeBodyLine'] ?? 0.0,
        horizonTiltAngle: _emaState['horizonTilt'] ?? 0.0,
        kneeAngle: _emaState['activeKnee'] ?? 0.0,
        faultKey: null,
        features12: PoseMetrics.zeroFeatures12,
        formStatus: 'Không thấy người tập — hãy lùi xa camera',
        isGoodForm: false,
        formConfidence: 0.0,
        fps: fps,
      );
    }

    // 1. Tính góc sinh cơ học hiển thị (trái / phải) với bộ lọc EMA (alpha = 0.4).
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

    final leftScore = _sideLikelihoodSum(pose, left: true);
    final rightScore = _sideLikelihoodSum(pose, left: false);
    final useLeft = leftScore >= rightScore;
    _preferLeftSide = useLeft;

    final rawPrimaryElbow = useLeft ? rawLeftElbow : rawRightElbow;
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
    final rawPrimaryKnee = useLeft
        ? (rawLeftKnee ?? rawRightKnee)
        : (rawRightKnee ?? rawLeftKnee);

    final hasValidElbow = rawPrimaryElbow != null;
    final hasValidBody = rawPrimaryBodyLine != null;
    final hasValidHorizon = rawPrimaryHorizon != null;
    final hasValidKnee = rawPrimaryKnee != null;

    final elbowAngle = _smooth('activeElbow', rawPrimaryElbow);
    final bodyLineAngle = _smooth('activeBodyLine', rawPrimaryBodyLine);
    final horizonTiltAngle = _smooth('horizonTilt', rawPrimaryHorizon);
    final kneeAngle = _smooth('activeKnee', rawPrimaryKnee);

    // 2. Trích xuất vector 12 đặc trưng khớp 1-1 với `scripts/pose_features.py`.
    final features12 = extractFeatures12(pose, minLikelihood: minLikelihood);

    if (exerciseType == PoseExerciseType.squat) {
      if (!hasValidKnee && !hasValidHorizon) {
        return PoseMetrics(
          reps: _reps,
          holdDuration: _holdDuration,
          stage: _stage,
          elbowAngle: elbowAngle,
          bodyLineAngle: bodyLineAngle,
          horizonTiltAngle: horizonTiltAngle,
          kneeAngle: kneeAngle,
          faultKey: null,
          features12: features12,
          formStatus: 'Đặt camera thấy rõ Hông - Gối - Cổ chân',
          isGoodForm: false,
          formConfidence: 0.0,
          fps: fps,
        );
      }
    } else if (!hasValidElbow && !hasValidHorizon) {
      if (exerciseType.isHoldBased) {
        _stage = 'IDLE';
      }
      return PoseMetrics(
        reps: _reps,
        holdDuration: _holdDuration,
        stage: _stage,
        elbowAngle: elbowAngle,
        bodyLineAngle: bodyLineAngle,
        horizonTiltAngle: horizonTiltAngle,
        kneeAngle: kneeAngle,
        faultKey: null,
        features12: features12,
        formStatus: 'Đặt camera thấy rõ Vai - Khuỷu - Hông',
        isGoodForm: false,
        formConfidence: 0.0,
        fps: fps,
      );
    }

    // 3. Thực thi máy trạng thái theo từng bài tập.
    switch (exerciseType) {
      case PoseExerciseType.pushup:
        final modelFeedback = _formEvaluator.evaluate(
          PoseExerciseType.pushup,
          features12,
        );
        return _evaluatePushup(
          elbowAngle: elbowAngle,
          bodyLineAngle: bodyLineAngle,
          horizonTiltAngle: horizonTiltAngle,
          kneeAngle: kneeAngle,
          hasValidElbow: hasValidElbow,
          hasValidBody: hasValidBody,
          features12: features12,
          modelFeedback: modelFeedback,
          fps: fps,
        );
      case PoseExerciseType.squat:
        return _evaluateSquat(
          now: now,
          elbowAngle: elbowAngle,
          bodyLineAngle: bodyLineAngle,
          horizonTiltAngle: horizonTiltAngle,
          kneeAngle: kneeAngle,
          hasValidKnee: hasValidKnee,
          hasValidHorizon: hasValidHorizon,
          features12: features12,
          fps: fps,
        );
      case PoseExerciseType.pullup:
        return _evaluatePullup(
          pose: pose,
          now: now,
          useLeft: useLeft,
          elbowAngle: elbowAngle,
          bodyLineAngle: bodyLineAngle,
          horizonTiltAngle: horizonTiltAngle,
          kneeAngle: kneeAngle,
          hasValidElbow: hasValidElbow,
          hasValidBody: hasValidBody,
          hasValidHorizon: hasValidHorizon,
          features12: features12,
          fps: fps,
        );
      case PoseExerciseType.plank:
        return _evaluatePlank(
          pose: pose,
          elbowAngle: elbowAngle,
          bodyLineAngle: bodyLineAngle,
          horizonTiltAngle: horizonTiltAngle,
          kneeAngle: kneeAngle,
          hasValidBody: hasValidBody,
          hasValidHorizon: hasValidHorizon,
          dt: dt,
          features12: features12,
          fps: fps,
        );
      case PoseExerciseType.frontLever:
        return _evaluateFrontLever(
          pose: pose,
          elbowAngle: elbowAngle,
          bodyLineAngle: bodyLineAngle,
          horizonTiltAngle: horizonTiltAngle,
          kneeAngle: kneeAngle,
          hasValidElbow: hasValidElbow,
          hasValidBody: hasValidBody,
          hasValidHorizon: hasValidHorizon,
          dt: dt,
          features12: features12,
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

  PoseMetrics _evaluatePushup({
    required double elbowAngle,
    required double bodyLineAngle,
    required double horizonTiltAngle,
    required double kneeAngle,
    required bool hasValidElbow,
    required bool hasValidBody,
    required List<double> features12,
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
    var confidence = _formEvaluator is PlaceholderFormEvaluator
        ? 0.0
        : modelFeedback.confidence;
    String? faultKey;

    if (hasValidBody && bodyLineAngle < 150.0) {
      isGoodForm = false;
      status = 'Võng/nhô hông (${bodyLineAngle.round()}°) — siết chặt bụng';
      confidence = 0.0;
      faultKey = 'pushup_hip';
    } else if (_formEvaluator is! PlaceholderFormEvaluator &&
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
      kneeAngle: kneeAngle,
      faultKey: faultKey,
      features12: features12,
      formStatus: status,
      isGoodForm: isGoodForm,
      formConfidence: confidence,
      fps: fps,
    );
  }

  PoseMetrics _evaluateSquat({
    required DateTime now,
    required double elbowAngle,
    required double bodyLineAngle,
    required double horizonTiltAngle,
    required double kneeAngle,
    required bool hasValidKnee,
    required bool hasValidHorizon,
    required List<double> features12,
    required double fps,
  }) {
    if (hasValidKnee) {
      if (kneeAngle < squatAttemptDeg) {
        _squatMinKneeDeg = math.min(_squatMinKneeDeg, kneeAngle);
      }

      if (kneeAngle < squatDownThresholdDeg) {
        _consecutiveDownFrames += 1;
        if (_consecutiveDownFrames >= squatRequiredDownFrames) {
          _hasEnteredDownPhase = true;
          _stage = 'DOWN';
          _shallowSquatWarningUntil = null;
        }
      } else {
        _consecutiveDownFrames = 0;
        if (!_hasEnteredDownPhase &&
            _squatMinKneeDeg < squatAttemptDeg &&
            kneeAngle > _squatMinKneeDeg + 14.0) {
          _shallowSquatWarningUntil = now.add(
            const Duration(milliseconds: 1300),
          );
          _squatMinKneeDeg = 180.0;
        }

        if (kneeAngle > squatUpThresholdDeg) {
          if (_hasEnteredDownPhase) {
            _reps += 1;
            _hasEnteredDownPhase = false;
            _shallowSquatWarningUntil = null;
          }
          _squatMinKneeDeg = 180.0;
          _stage = 'UP';
        } else if (_stage == 'IDLE') {
          _stage = 'UP';
        }
      }
    }

    var isGoodForm = true;
    var status = _stage == 'DOWN'
        ? 'Độ sâu tốt (${kneeAngle.round()}°)'
        : 'Tư thế chuẩn';
    String? faultKey;

    if (hasValidHorizon && horizonTiltAngle < 45.0) {
      isGoodForm = false;
      status = 'Gập lưng sâu — giữ ngực thẳng lên';
      faultKey = 'squat_lean';
    } else if (_shallowSquatWarningUntil != null &&
        now.isBefore(_shallowSquatWarningUntil!)) {
      isGoodForm = false;
      status = 'Xuống chưa đủ sâu — hạ hông thấp hơn';
      faultKey = 'squat_shallow';
    }

    return PoseMetrics(
      reps: _reps,
      holdDuration: _holdDuration,
      stage: _stage,
      elbowAngle: elbowAngle,
      bodyLineAngle: bodyLineAngle,
      horizonTiltAngle: horizonTiltAngle,
      kneeAngle: kneeAngle,
      faultKey: faultKey,
      features12: features12,
      formStatus: status,
      isGoodForm: isGoodForm,
      formConfidence: 0.0,
      fps: fps,
    );
  }

  PoseMetrics _evaluatePullup({
    required Pose pose,
    required DateTime now,
    required bool useLeft,
    required double elbowAngle,
    required double bodyLineAngle,
    required double horizonTiltAngle,
    required double kneeAngle,
    required bool hasValidElbow,
    required bool hasValidBody,
    required bool hasValidHorizon,
    required List<double> features12,
    required double fps,
  }) {
    final nose = _validLandmark(pose, PoseLandmarkType.nose);
    final wrist =
        _validLandmark(
          pose,
          useLeft ? PoseLandmarkType.leftWrist : PoseLandmarkType.rightWrist,
        ) ??
        _validLandmark(
          pose,
          useLeft ? PoseLandmarkType.rightWrist : PoseLandmarkType.leftWrist,
        );
    final hip =
        _validLandmark(
          pose,
          useLeft ? PoseLandmarkType.leftHip : PoseLandmarkType.rightHip,
        ) ??
        _validLandmark(
          pose,
          useLeft ? PoseLandmarkType.rightHip : PoseLandmarkType.leftHip,
        );

    final hasHangOrientation = wrist == null || hip == null || wrist.y < hip.y;
    final noseAboveWrist =
        wrist != null &&
        hip != null &&
        wrist.y < hip.y &&
        nose != null &&
        nose.y <= wrist.y + 12.0;

    final atTop =
        hasHangOrientation &&
        ((hasValidElbow && elbowAngle < pullupUpThresholdDeg) ||
            noseAboveWrist);

    if (atTop) {
      _pullConsecutiveUpFrames += 1;
      if (_pullConsecutiveUpFrames >= pullupRequiredUpFrames) {
        if (_hasReachedPullPeak &&
            _pullLeftPeak &&
            _pullMaxElbowSincePeak < pullupDownThresholdDeg) {
          _halfRepWarningUntil = now.add(const Duration(milliseconds: 1400));
          _pullLeftPeak = false;
          _pullMaxElbowSincePeak = elbowAngle;
        }
        _hasReachedPullPeak = true;
        _stage = 'UP';
      }
    } else {
      _pullConsecutiveUpFrames = 0;
      if (_hasReachedPullPeak && hasValidElbow && elbowAngle > 95.0) {
        _pullLeftPeak = true;
        _pullMaxElbowSincePeak = math.max(_pullMaxElbowSincePeak, elbowAngle);
        if (elbowAngle < 85.0 &&
            _pullMaxElbowSincePeak < pullupDownThresholdDeg) {
          _halfRepWarningUntil = now.add(const Duration(milliseconds: 1400));
        }
      }

      if (hasValidElbow && elbowAngle > pullupDownThresholdDeg) {
        if (_hasReachedPullPeak) {
          _reps += 1;
          _hasReachedPullPeak = false;
          _pullLeftPeak = false;
          _pullMaxElbowSincePeak = 0.0;
          _halfRepWarningUntil = null;
        }
        _stage = 'DOWN';
      } else if (_stage == 'IDLE') {
        _stage = 'DOWN';
      }
    }

    var isGoodForm = true;
    var status = _stage == 'UP' ? 'Đỉnh kéo tốt' : 'Tư thế ổn định';
    String? faultKey;

    if ((hasValidHorizon && horizonTiltAngle < 68.0) ||
        (hasValidBody && bodyLineAngle < 142.0)) {
      isGoodForm = false;
      status = 'Lắc người — giữ thân ổn định';
      faultKey = 'pullup_swing';
    } else if (_halfRepWarningUntil != null &&
        now.isBefore(_halfRepWarningUntil!)) {
      isGoodForm = false;
      status = 'Chưa duỗi hết tay (> 155°) ở điểm dưới';
      faultKey = 'pullup_half_rep';
    }

    return PoseMetrics(
      reps: _reps,
      holdDuration: _holdDuration,
      stage: _stage,
      elbowAngle: elbowAngle,
      bodyLineAngle: bodyLineAngle,
      horizonTiltAngle: horizonTiltAngle,
      kneeAngle: kneeAngle,
      faultKey: faultKey,
      features12: features12,
      formStatus: status,
      isGoodForm: isGoodForm,
      formConfidence: 0.0,
      fps: fps,
    );
  }

  PoseMetrics _evaluatePlank({
    required Pose pose,
    required double elbowAngle,
    required double bodyLineAngle,
    required double horizonTiltAngle,
    required double kneeAngle,
    required bool hasValidBody,
    required bool hasValidHorizon,
    required Duration dt,
    required List<double> features12,
    required double fps,
  }) {
    final hasTorsoVisible =
        (_validLandmark(pose, PoseLandmarkType.leftShoulder) != null ||
            _validLandmark(pose, PoseLandmarkType.rightShoulder) != null) &&
        (_validLandmark(pose, PoseLandmarkType.leftHip) != null ||
            _validLandmark(pose, PoseLandmarkType.rightHip) != null);

    if (!hasTorsoVisible) {
      _stage = 'IDLE';
      return PoseMetrics(
        reps: _reps,
        holdDuration: _holdDuration,
        stage: _stage,
        elbowAngle: elbowAngle,
        bodyLineAngle: bodyLineAngle,
        horizonTiltAngle: horizonTiltAngle,
        kneeAngle: kneeAngle,
        faultKey: null,
        features12: features12,
        formStatus: 'Đưa toàn bộ cơ thể vào khung hình',
        isGoodForm: false,
        formConfidence: 0.0,
        fps: fps,
      );
    }

    if (hasValidHorizon && horizonTiltAngle > 45.0) {
      _stage = 'IDLE';
      return PoseMetrics(
        reps: _reps,
        holdDuration: _holdDuration,
        stage: _stage,
        elbowAngle: elbowAngle,
        bodyLineAngle: bodyLineAngle,
        horizonTiltAngle: horizonTiltAngle,
        kneeAngle: kneeAngle,
        faultKey: null,
        features12: features12,
        formStatus: 'Vào tư thế Plank nằm ngang để bấm giờ',
        isGoodForm: false,
        formConfidence: 0.0,
        fps: fps,
      );
    }

    final badAlignment =
        !hasValidBody ||
        bodyLineAngle < plankMinBodyLineDeg ||
        (hasValidHorizon && horizonTiltAngle > plankMaxHorizonTiltDeg);

    if (badAlignment) {
      _stage = 'IDLE';
      return PoseMetrics(
        reps: _reps,
        holdDuration: _holdDuration,
        stage: _stage,
        elbowAngle: elbowAngle,
        bodyLineAngle: bodyLineAngle,
        horizonTiltAngle: horizonTiltAngle,
        kneeAngle: kneeAngle,
        faultKey: 'plank_hip',
        features12: features12,
        formStatus: 'Võng/nhô hông (${bodyLineAngle.round()}°) — giữ thẳng lưng',
        isGoodForm: false,
        formConfidence: 0.0,
        fps: fps,
      );
    }

    _stage = 'HOLD';
    _holdDuration += dt;
    return PoseMetrics(
      reps: _reps,
      holdDuration: _holdDuration,
      stage: _stage,
      elbowAngle: elbowAngle,
      bodyLineAngle: bodyLineAngle,
      horizonTiltAngle: horizonTiltAngle,
      kneeAngle: kneeAngle,
      faultKey: null,
      features12: features12,
      formStatus: 'Chuẩn form Plank',
      isGoodForm: true,
      formConfidence: 0.0,
      fps: fps,
    );
  }

  PoseMetrics _evaluateFrontLever({
    required Pose pose,
    required double elbowAngle,
    required double bodyLineAngle,
    required double horizonTiltAngle,
    required double kneeAngle,
    required bool hasValidElbow,
    required bool hasValidBody,
    required bool hasValidHorizon,
    required Duration dt,
    required List<double> features12,
    required double fps,
  }) {
    final hasTorsoVisible =
        (_validLandmark(pose, PoseLandmarkType.leftShoulder) != null ||
            _validLandmark(pose, PoseLandmarkType.rightShoulder) != null) &&
        (_validLandmark(pose, PoseLandmarkType.leftHip) != null ||
            _validLandmark(pose, PoseLandmarkType.rightHip) != null);

    if (!hasTorsoVisible) {
      _stage = 'IDLE';
      return PoseMetrics(
        reps: _reps,
        holdDuration: _holdDuration,
        stage: _stage,
        elbowAngle: elbowAngle,
        bodyLineAngle: bodyLineAngle,
        horizonTiltAngle: horizonTiltAngle,
        kneeAngle: kneeAngle,
        faultKey: null,
        features12: features12,
        formStatus: 'Đưa toàn bộ cơ thể vào khung hình',
        isGoodForm: false,
        formConfidence: 0.0,
        fps: fps,
      );
    }

    final feedback = _formEvaluator.evaluate(
      PoseExerciseType.frontLever,
      features12,
    );

    if (_formEvaluator is PlaceholderFormEvaluator) {
      // Nếu đang cắm PlaceholderFormEvaluator (ví dụ test đơn thuần chưa có TFLite),
      // kết hợp thêm ngưỡng sinh cơ học để giữ nguyên hành vi an toàn.
      final isHoldingClean =
          hasValidElbow &&
          elbowAngle > frontLeverMinElbowDeg &&
          hasValidBody &&
          bodyLineAngle > frontLeverMinBodyLineDeg &&
          hasValidHorizon &&
          horizonTiltAngle <= frontLeverMaxHorizonTiltDeg;

      if (isHoldingClean) {
        _stage = 'HOLD';
        _holdDuration += dt;
        return PoseMetrics(
          reps: _reps,
          holdDuration: _holdDuration,
          stage: _stage,
          elbowAngle: elbowAngle,
          bodyLineAngle: bodyLineAngle,
          horizonTiltAngle: horizonTiltAngle,
          kneeAngle: kneeAngle,
          faultKey: null,
          features12: features12,
          formStatus: feedback.status,
          isGoodForm: true,
          formConfidence: feedback.confidence,
          fps: fps,
        );
      }

      _stage = 'IDLE';
      final String cue;
      final String faultKey;
      if (!(hasValidHorizon && horizonTiltAngle <= frontLeverMaxHorizonTiltDeg)) {
        cue =
            'Giữ trục Vai-Hông song song sàn (lệch ${horizonTiltAngle.toStringAsFixed(0)}° > 15°)';
        faultKey = 'fl_hip_sag';
      } else if (!(hasValidElbow && elbowAngle > frontLeverMinElbowDeg)) {
        cue = 'Khóa thẳng khuỷu tay (> 155°)';
        faultKey = 'fl_bent_arms';
      } else {
        cue = 'Duỗi thẳng lưng - hông - chân (> 155°)';
        faultKey = 'fl_hip_sag';
      }
      return PoseMetrics(
        reps: _reps,
        holdDuration: _holdDuration,
        stage: _stage,
        elbowAngle: elbowAngle,
        bodyLineAngle: bodyLineAngle,
        horizonTiltAngle: horizonTiltAngle,
        kneeAngle: kneeAngle,
        faultKey: faultKey,
        features12: features12,
        formStatus: cue,
        isGoodForm: false,
        formConfidence: 0.0,
        fps: fps,
      );
    }

    final isConfidentGood =
        feedback.isGoodForm &&
        feedback.status == 'Chuẩn form' &&
        feedback.confidence >= frontLeverMinConfidence;

    if (isConfidentGood) {
      _stage = 'HOLD';
      _holdDuration += dt;
    } else {
      _stage = 'IDLE';
    }

    final faultKey = isConfidentGood
        ? null
        : switch (feedback.status) {
            'Cong tay' => 'fl_bent_arms',
            'Chân thấp' => 'fl_legs_low',
            'Chân cao' => 'fl_legs_high',
            'Không gồng bụng' => 'fl_hip_sag',
            _ => null,
          };

    return PoseMetrics(
      reps: _reps,
      holdDuration: _holdDuration,
      stage: _stage,
      elbowAngle: elbowAngle,
      bodyLineAngle: bodyLineAngle,
      horizonTiltAngle: horizonTiltAngle,
      kneeAngle: kneeAngle,
      faultKey: faultKey,
      features12: features12,
      formStatus: feedback.status,
      isGoodForm: isConfidentGood,
      formConfidence: feedback.confidence,
      fps: fps,
    );
  }
}
