import 'dart:math' as math;
import 'dart:ui';

import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';

import '../data/pose_exercise_catalog.dart';
import '../models/pose_exercise_config.dart';
import '../models/pose_metrics.dart';
import 'form_evaluator.dart';
import 'pose_engines.dart';

/// Bộ phân tích sinh cơ học thời gian thực theo kiến trúc **Data-Driven Config**:
/// - Toàn bộ 30 bài tập cơ bản Calisthenics / Bodyweight được cấu hình trong [PoseExerciseCatalog]
///   và thực thi qua 3 bộ máy xử lý lõi: [RepEngine], [HoldEngine], [AlternatingEngine].
/// - Riêng kỹ năng `Front Lever` giữ nguyên mô hình `front_lever_form.tflite` (5 nhãn).
/// - Giữ nguyên 100% các hàm toán học tĩnh (`computeJointAngleDeg`, `calcNormalizedAngle`,
///   `computeHorizonTiltDeg`, `extractFeatures12`) để tương thích ngược tuyệt đối.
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

  // Các hằng số tương thích ngược với bộ kiểm thử hiện có.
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

  final RepEngine _repEngine = RepEngine();
  final HoldEngine _holdEngine = HoldEngine();
  final AlternatingEngine _alternatingEngine = AlternatingEngine();

  int _reps = 0;
  Duration _holdDuration = Duration.zero;
  String _stage = 'IDLE';
  DateTime? _lastFrameTimestamp;
  bool _preferLeftSide = true;
  double? _baselineAnkleY;

  // Bộ nhớ trạng thái EMA cho các góc hiển thị trên HUD & khung xương.
  final Map<String, double> _emaState = <String, double>{};

  int get reps => _reps;
  Duration get holdDuration => _holdDuration;
  String get stage => _stage;
  bool get preferLeftSide => _preferLeftSide;

  /// Đặt lại toàn bộ bộ đếm Rep, Hold Timer, trạng thái engine, EMA và bộ đệm Evaluator.
  void reset() {
    _reps = 0;
    _holdDuration = Duration.zero;
    _stage = 'IDLE';
    _lastFrameTimestamp = null;
    _baselineAnkleY = null;
    _emaState.clear();
    _repEngine.reset();
    _holdEngine.reset();
    _alternatingEngine.reset();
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

  /// Port 1-1 `features_from_xy(xy)` trong `scripts/pose_features.py` (12 đặc trưng).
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

  Offset? _validOffset(Pose pose, PoseLandmarkType type) {
    final lm = _validLandmark(pose, type);
    return lm == null ? null : Offset(lm.x, lm.y);
  }

  double? _angleFromTypes(
    Pose pose,
    PoseLandmarkType aType,
    PoseLandmarkType bType,
    PoseLandmarkType cType,
  ) {
    final a = _validOffset(pose, aType);
    final b = _validOffset(pose, bType);
    final c = _validOffset(pose, cType);
    if (a == null || b == null || c == null) return null;
    return computeJointAngleDeg(a, b, c);
  }

  double? _horizonTiltForSide(Pose pose, {required bool left}) {
    final shoulder = _validOffset(
      pose,
      left ? PoseLandmarkType.leftShoulder : PoseLandmarkType.rightShoulder,
    );
    final hip = _validOffset(
      pose,
      left ? PoseLandmarkType.leftHip : PoseLandmarkType.rightHip,
    );
    if (shoulder == null || hip == null) return null;
    return computeHorizonTiltDeg(shoulder, hip);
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

  Duration _computeFrameDelta(DateTime now) {
    final prev = _lastFrameTimestamp;
    _lastFrameTimestamp = now;
    if (prev == null) return Duration.zero;
    final diffMs = now.difference(prev).inMilliseconds;
    if (diffMs <= 0) return Duration.zero;
    // Chặn bước nhảy lớn (> 500ms) khi app vừa resume hoặc treo tạm thời.
    return Duration(milliseconds: diffMs.clamp(0, 500));
  }

  /// Trích xuất bản chụp tín hiệu cho frame hiện tại dùng chung cho cả 3 engine lõi.
  PoseFrameSnapshot buildSnapshot(Pose pose, {required bool useLeft}) {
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
    final rawLeftShoulder = _angleFromTypes(
      pose,
      PoseLandmarkType.leftHip,
      PoseLandmarkType.leftShoulder,
      PoseLandmarkType.leftElbow,
    );
    final rawRightShoulder = _angleFromTypes(
      pose,
      PoseLandmarkType.rightHip,
      PoseLandmarkType.rightShoulder,
      PoseLandmarkType.rightElbow,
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

    final rawPrimaryElbow = useLeft ? rawLeftElbow : rawRightElbow;
    final rawPrimaryShoulder = useLeft
        ? (rawLeftShoulder ?? rawRightShoulder)
        : (rawRightShoulder ?? rawLeftShoulder);
    final rawPrimaryHip = useLeft
        ? (rawLeftHip ?? rawRightHip)
        : (rawRightHip ?? rawLeftHip);
    final rawPrimaryKnee = useLeft
        ? (rawLeftKnee ?? rawRightKnee)
        : (rawRightKnee ?? rawLeftKnee);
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

    final elbow = rawPrimaryElbow != null
        ? _smooth('activeElbow', rawPrimaryElbow)
        : null;
    final shoulder = rawPrimaryShoulder != null
        ? _smooth('activeShoulder', rawPrimaryShoulder)
        : null;
    final hip = rawPrimaryHip != null
        ? _smooth('activeHip', rawPrimaryHip)
        : null;
    final knee = rawPrimaryKnee != null
        ? _smooth('activeKnee', rawPrimaryKnee)
        : null;
    final bodyLine = rawPrimaryBodyLine != null
        ? _smooth('activeBodyLine', rawPrimaryBodyLine)
        : null;
    final horizon = rawPrimaryHorizon != null
        ? _smooth('horizonTilt', rawPrimaryHorizon)
        : null;

    final pShoulder =
        _validOffset(
          pose,
          useLeft ? PoseLandmarkType.leftShoulder : PoseLandmarkType.rightShoulder,
        ) ??
        _validOffset(
          pose,
          useLeft ? PoseLandmarkType.rightShoulder : PoseLandmarkType.leftShoulder,
        );
    final pElbow =
        _validOffset(
          pose,
          useLeft ? PoseLandmarkType.leftElbow : PoseLandmarkType.rightElbow,
        ) ??
        _validOffset(
          pose,
          useLeft ? PoseLandmarkType.rightElbow : PoseLandmarkType.leftElbow,
        );
    final pWrist =
        _validOffset(
          pose,
          useLeft ? PoseLandmarkType.leftWrist : PoseLandmarkType.rightWrist,
        ) ??
        _validOffset(
          pose,
          useLeft ? PoseLandmarkType.rightWrist : PoseLandmarkType.leftWrist,
        );
    final pHip =
        _validOffset(
          pose,
          useLeft ? PoseLandmarkType.leftHip : PoseLandmarkType.rightHip,
        ) ??
        _validOffset(
          pose,
          useLeft ? PoseLandmarkType.rightHip : PoseLandmarkType.leftHip,
        );
    final pAnkle =
        _validOffset(
          pose,
          useLeft ? PoseLandmarkType.leftAnkle : PoseLandmarkType.rightAnkle,
        ) ??
        _validOffset(
          pose,
          useLeft ? PoseLandmarkType.rightAnkle : PoseLandmarkType.leftAnkle,
        );
    final pHeel =
        _validOffset(
          pose,
          useLeft ? PoseLandmarkType.leftHeel : PoseLandmarkType.rightHeel,
        ) ??
        _validOffset(
          pose,
          useLeft ? PoseLandmarkType.rightHeel : PoseLandmarkType.leftHeel,
        );
    final pFootIndex =
        _validOffset(
          pose,
          useLeft
              ? PoseLandmarkType.leftFootIndex
              : PoseLandmarkType.rightFootIndex,
        ) ??
        _validOffset(
          pose,
          useLeft
              ? PoseLandmarkType.rightFootIndex
              : PoseLandmarkType.leftFootIndex,
        );

    final hasTorsoVisible =
        (_validLandmark(pose, PoseLandmarkType.leftShoulder) != null ||
            _validLandmark(pose, PoseLandmarkType.rightShoulder) != null) &&
        (_validLandmark(pose, PoseLandmarkType.leftHip) != null ||
            _validLandmark(pose, PoseLandmarkType.rightHip) != null);

    // Ước lượng chiều dài chân để chuẩn hóa độ bật nhảy (Jump Squat) & nhón gót (Calf Raise).
    double legScale = 1.0;
    if (pHip != null && pAnkle != null) {
      final d = (pAnkle - pHip).distance;
      if (d > 10.0) legScale = d;
    }

    var ankleLiftRatio = 0.0;
    if (pAnkle != null) {
      final prevBase = _baselineAnkleY;
      if (prevBase == null || pAnkle.dy > prevBase) {
        _baselineAnkleY = pAnkle.dy;
      } else {
        // Bám chậm vị trí mặt sàn để thích ứng khi người tập đổi góc quay nhẹ.
        _baselineAnkleY = prevBase * 0.992 + pAnkle.dy * 0.008;
      }
      if (legScale > 10.0) {
        ankleLiftRatio = ((_baselineAnkleY! - pAnkle.dy) / legScale).clamp(
          0.0,
          1.0,
        );
      }
    }

    var heelLiftRatio = 0.0;
    if (pHeel != null && pFootIndex != null) {
      final footLen = math.max((pHeel - pFootIndex).distance, 12.0);
      // Trong hệ ảnh Y hướng xuống: gót nhón lên thì `pHeel.dy` nhỏ hơn `pFootIndex.dy`.
      heelLiftRatio = ((pFootIndex.dy - pHeel.dy) / footLen).clamp(-0.5, 1.0);
    }

    return PoseFrameSnapshot(
      elbowAngle: elbow,
      kneeAngle: knee,
      hipAngle: hip,
      bodyLineAngle: bodyLine,
      shoulderAngle: shoulder,
      horizonTiltAngle: horizon,
      leftHipAngle: rawLeftHip,
      rightHipAngle: rawRightHip,
      leftKneeAngle: rawLeftKnee,
      rightKneeAngle: rawRightKnee,
      nosePos: _validOffset(pose, PoseLandmarkType.nose),
      primaryShoulderPos: pShoulder,
      primaryElbowPos: pElbow,
      primaryWristPos: pWrist,
      primaryHipPos: pHip,
      primaryAnklePos: pAnkle,
      leftWristPos: _validOffset(pose, PoseLandmarkType.leftWrist),
      rightWristPos: _validOffset(pose, PoseLandmarkType.rightWrist),
      leftShoulderPos: _validOffset(pose, PoseLandmarkType.leftShoulder),
      rightShoulderPos: _validOffset(pose, PoseLandmarkType.rightShoulder),
      leftAnklePos: _validOffset(pose, PoseLandmarkType.leftAnkle),
      rightAnklePos: _validOffset(pose, PoseLandmarkType.rightAnkle),
      primaryHeelPos: pHeel,
      primaryFootIndexPos: pFootIndex,
      hasTorsoVisible: hasTorsoVisible,
      ankleLiftRatio: ankleLiftRatio,
      heelLiftRatio: heelLiftRatio,
    );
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
    final config = PoseExerciseCatalog.configFor(exerciseType);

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
        primaryAngleLabel: config.primarySignal.shortLabel,
        primaryAngleValue: _displayPrimaryValue(config.primarySignal),
        faultKey: null,
        features12: PoseMetrics.zeroFeatures12,
        formStatus: 'Không thấy người tập — hãy lùi xa camera',
        isGoodForm: false,
        formConfidence: 0.0,
        fps: fps,
      );
    }

    final leftScore = _sideLikelihoodSum(pose, left: true);
    final rightScore = _sideLikelihoodSum(pose, left: false);
    final useLeft = leftScore >= rightScore;
    _preferLeftSide = useLeft;

    final snap = buildSnapshot(pose, useLeft: useLeft);
    final elbowAngle = snap.elbowAngle ?? (_emaState['activeElbow'] ?? 0.0);
    final bodyLineAngle =
        snap.bodyLineAngle ?? (_emaState['activeBodyLine'] ?? 0.0);
    final horizonTiltAngle =
        snap.horizonTiltAngle ?? (_emaState['horizonTilt'] ?? 0.0);
    final kneeAngle = snap.kneeAngle ?? (_emaState['activeKnee'] ?? 0.0);
    final primaryValue =
        snap.signalValue(config.primarySignal) ??
        _displayPrimaryValue(config.primarySignal);

    final features12 = extractFeatures12(pose, minLikelihood: minLikelihood);

    // Kiểm tra tối thiểu vùng khớp chính hiển thị trước khi chạy máy trạng thái.
    final hasPrimary = snap.signalValue(config.primarySignal) != null;
    final hasSecondary = snap.signalValue(config.secondarySignal) != null;
    if (config.engineKind != PoseEngineKind.frontLeverModel &&
        !hasPrimary &&
        !hasSecondary &&
        !snap.hasTorsoVisible) {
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
        primaryAngleLabel: config.primarySignal.shortLabel,
        primaryAngleValue: primaryValue,
        faultKey: null,
        features12: features12,
        formStatus: config.visibilityHint,
        isGoodForm: false,
        formConfidence: 0.0,
        fps: fps,
      );
    }

    // Luồng riêng cho Front Lever (giữ nguyên TFLite 5 nhãn).
    if (config.engineKind == PoseEngineKind.frontLeverModel) {
      return _evaluateFrontLever(
        pose: pose,
        elbowAngle: elbowAngle,
        bodyLineAngle: bodyLineAngle,
        horizonTiltAngle: horizonTiltAngle,
        kneeAngle: kneeAngle,
        hasValidElbow: snap.elbowAngle != null,
        hasValidBody: snap.bodyLineAngle != null,
        hasValidHorizon: snap.horizonTiltAngle != null,
        dt: dt,
        features12: features12,
        fps: fps,
      );
    }

    // 3 bộ máy xử lý lõi cho toàn bộ 30 bài cơ bản.
    final PoseEngineOutput out = switch (config.engineKind) {
      PoseEngineKind.rep => _repEngine.process(
        config: config,
        frame: snap,
        now: now,
      ),
      PoseEngineKind.hold => _holdEngine.process(
        config: config,
        frame: snap,
        dt: dt,
      ),
      PoseEngineKind.alternating => _alternatingEngine.process(
        config: config,
        frame: snap,
      ),
      PoseEngineKind.frontLeverModel => throw StateError('Handled above'),
    };

    _reps = out.reps;
    _holdDuration = out.holdDuration;
    _stage = out.stage;

    var isGoodForm = out.isGoodForm;
    var status = out.formStatus;
    var faultKey = out.faultKey;
    var confidence = 0.0;

    // Bảo toàn tích hợp `FormEvaluator` cho Push-up gốc.
    if (config.usePushupEvaluator) {
      final modelFeedback = _formEvaluator.evaluate(
        PoseExerciseType.pushup,
        features12,
      );
      confidence = _formEvaluator is PlaceholderFormEvaluator
          ? 0.0
          : modelFeedback.confidence;
      if (snap.bodyLineAngle != null && snap.bodyLineAngle! < 150.0) {
        isGoodForm = false;
        status = 'Võng/nhô hông (${bodyLineAngle.round()}°) — siết chặt bụng';
        confidence = 0.0;
        faultKey = 'pushup_hip';
      } else if (_formEvaluator is! PlaceholderFormEvaluator &&
          !modelFeedback.isGoodForm) {
        isGoodForm = false;
        status = modelFeedback.status;
      } else if (out.isGoodForm) {
        isGoodForm = modelFeedback.isGoodForm;
        status = modelFeedback.status;
      }
    }

    return PoseMetrics(
      reps: _reps,
      holdDuration: _holdDuration,
      stage: _stage,
      elbowAngle: elbowAngle,
      bodyLineAngle: bodyLineAngle,
      horizonTiltAngle: horizonTiltAngle,
      kneeAngle: kneeAngle,
      primaryAngleLabel: config.primarySignal.shortLabel,
      primaryAngleValue: primaryValue,
      faultKey: faultKey,
      features12: features12,
      formStatus: status,
      isGoodForm: isGoodForm,
      formConfidence: confidence,
      fps: fps,
    );
  }

  double _displayPrimaryValue(PoseMetricSignal signal) => switch (signal) {
    PoseMetricSignal.elbow => _emaState['activeElbow'] ?? 0.0,
    PoseMetricSignal.knee => _emaState['activeKnee'] ?? 0.0,
    PoseMetricSignal.hip => _emaState['activeHip'] ?? 0.0,
    PoseMetricSignal.bodyLine => _emaState['activeBodyLine'] ?? 0.0,
    PoseMetricSignal.shoulder => _emaState['activeShoulder'] ?? 0.0,
    PoseMetricSignal.horizonTilt => _emaState['horizonTilt'] ?? 0.0,
    PoseMetricSignal.ankleLift => 0.0,
    PoseMetricSignal.heelLift => 0.0,
  };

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
        primaryAngleLabel: 'Khuỷu',
        primaryAngleValue: elbowAngle,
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
          primaryAngleLabel: 'Khuỷu',
          primaryAngleValue: elbowAngle,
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
        primaryAngleLabel: 'Khuỷu',
        primaryAngleValue: elbowAngle,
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
      primaryAngleLabel: 'Khuỷu',
      primaryAngleValue: elbowAngle,
      faultKey: faultKey,
      features12: features12,
      formStatus: feedback.status,
      isGoodForm: isConfidentGood,
      formConfidence: feedback.confidence,
      fps: fps,
    );
  }
}
