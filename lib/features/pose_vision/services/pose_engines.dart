import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/foundation.dart';

import '../models/pose_exercise_config.dart';
import '../models/pose_metrics.dart';

/// Bản chụp tín hiệu sinh cơ học tại 1 khung hình (độc lập với `Pose` của ML Kit để dễ Unit Test).
@immutable
class PoseFrameSnapshot {
  const PoseFrameSnapshot({
    this.elbowAngle,
    this.kneeAngle,
    this.hipAngle,
    this.bodyLineAngle,
    this.shoulderAngle,
    this.horizonTiltAngle,
    this.leftHipAngle,
    this.rightHipAngle,
    this.leftKneeAngle,
    this.rightKneeAngle,
    this.nosePos,
    this.primaryShoulderPos,
    this.primaryElbowPos,
    this.primaryWristPos,
    this.primaryHipPos,
    this.primaryAnklePos,
    this.leftWristPos,
    this.rightWristPos,
    this.leftShoulderPos,
    this.rightShoulderPos,
    this.leftAnklePos,
    this.rightAnklePos,
    this.primaryHeelPos,
    this.primaryFootIndexPos,
    this.hasTorsoVisible = false,
    this.ankleLiftRatio = 0.0,
    this.heelLiftRatio = 0.0,
  });

  final double? elbowAngle;
  final double? kneeAngle;
  final double? hipAngle;
  final double? bodyLineAngle;
  final double? shoulderAngle;
  final double? horizonTiltAngle;

  // Tín hiệu riêng trái / phải cho AlternatingEngine (Mountain Climbers, High Knees).
  final double? leftHipAngle;
  final double? rightHipAngle;
  final double? leftKneeAngle;
  final double? rightKneeAngle;

  // Tọa độ khớp 2D (hệ tọa độ ảnh: trục Y hướng xuống dưới).
  final Offset? nosePos;
  final Offset? primaryShoulderPos;
  final Offset? primaryElbowPos;
  final Offset? primaryWristPos;
  final Offset? primaryHipPos;
  final Offset? primaryAnklePos;
  final Offset? leftWristPos;
  final Offset? rightWristPos;
  final Offset? leftShoulderPos;
  final Offset? rightShoulderPos;
  final Offset? leftAnklePos;
  final Offset? rightAnklePos;
  final Offset? primaryHeelPos;
  final Offset? primaryFootIndexPos;

  final bool hasTorsoVisible;

  /// Độ bật cao cổ chân so với vị trí gốc (chuẩn hóa theo chiều dài chân; dương = bật lên cao).
  final double ankleLiftRatio;

  /// Độ nâng gót chân so với mũi chân theo trục Y (chuẩn hóa theo chiều dài bàn chân/ống chân).
  final double heelLiftRatio;

  double? signalValue(PoseMetricSignal signal) => switch (signal) {
    PoseMetricSignal.elbow => elbowAngle,
    PoseMetricSignal.knee => kneeAngle,
    PoseMetricSignal.hip => hipAngle,
    PoseMetricSignal.bodyLine => bodyLineAngle,
    PoseMetricSignal.shoulder => shoulderAngle,
    PoseMetricSignal.horizonTilt => horizonTiltAngle,
    PoseMetricSignal.ankleLift => ankleLiftRatio,
    PoseMetricSignal.heelLift => heelLiftRatio,
  };

  double? get _shoulderWidth {
    final l = leftShoulderPos;
    final r = rightShoulderPos;
    if (l == null || r == null) return null;
    final d = (l - r).distance;
    return d > 1e-4 ? d : null;
  }

  double? get _torsoLength {
    final s = primaryShoulderPos;
    final h = primaryHipPos;
    if (s == null || h == null) return null;
    final d = (s - h).distance;
    return d > 1e-4 ? d : null;
  }

  double? get wristDistanceRatio {
    final l = leftWristPos;
    final r = rightWristPos;
    final sw = _shoulderWidth;
    if (l == null || r == null || sw == null) return null;
    return (l - r).distance / sw;
  }

  double? get ankleDistanceRatio {
    final l = leftAnklePos;
    final r = rightAnklePos;
    final sw = _shoulderWidth;
    if (l == null || r == null || sw == null) return null;
    return (l - r).distance / sw;
  }

  double? get hipShoulderXRatio {
    final s = primaryShoulderPos;
    final h = primaryHipPos;
    final tl = _torsoLength;
    if (s == null || h == null || tl == null) return null;
    return (h.dx - s.dx).abs() / tl;
  }

  double? get elbowShoulderXRatio {
    final s = primaryShoulderPos;
    final e = primaryElbowPos;
    final tl = _torsoLength;
    if (s == null || e == null || tl == null) return null;
    return (e.dx - s.dx).abs() / tl;
  }
}

/// Kết quả trả về của 1 engine lõi cho khung hình hiện tại.
@immutable
class PoseEngineOutput {
  const PoseEngineOutput({
    required this.reps,
    required this.holdDuration,
    required this.stage,
    required this.formStatus,
    required this.isGoodForm,
    this.faultKey,
  });

  final int reps;
  final Duration holdDuration;
  final String stage;
  final String formStatus;
  final bool isGoodForm;
  final String? faultKey;
}

/// Bộ đánh giá các quy tắc hình học dùng chung cho cả 3 engine lõi.
class PoseRuleEvaluator {
  const PoseRuleEvaluator._();

  /// Trả về quy tắc đầu tiên bị vi phạm, hoặc `null` nếu hợp lệ.
  static PoseFormRule? firstViolation(
    List<PoseFormRule> rules,
    PoseFrameSnapshot frame, {
    bool onlyHoldGates = false,
  }) {
    for (final rule in rules) {
      if (onlyHoldGates && !rule.holdGate) continue;
      if (_isViolated(rule, frame)) {
        return rule;
      }
    }
    return null;
  }

  static bool _isViolated(PoseFormRule rule, PoseFrameSnapshot frame) {
    switch (rule.checkType) {
      case PoseFormCheckType.minValue:
        final v = rule.signal != null ? frame.signalValue(rule.signal!) : null;
        if (v == null) return rule.requireVisibility;
        return rule.min != null && v < rule.min!;

      case PoseFormCheckType.maxValue:
        final v = rule.signal != null ? frame.signalValue(rule.signal!) : null;
        if (v == null) return rule.requireVisibility;
        return rule.max != null && v > rule.max!;

      case PoseFormCheckType.range:
        final v = rule.signal != null ? frame.signalValue(rule.signal!) : null;
        if (v == null) return rule.requireVisibility;
        final below = rule.min != null && v < rule.min!;
        final above = rule.max != null && v > rule.max!;
        return below || above;

      case PoseFormCheckType.wristAboveShoulder:
        final w = frame.primaryWristPos;
        final s = frame.primaryShoulderPos;
        if (w == null || s == null) return rule.requireVisibility;
        // Hệ tọa độ ảnh: trục Y hướng xuống -> cao hơn nghĩa là `y` nhỏ hơn.
        return w.dy >= s.dy;

      case PoseFormCheckType.noseAboveWrist:
        final n = frame.nosePos;
        final w = frame.primaryWristPos;
        if (n == null || w == null) return rule.requireVisibility;
        return n.dy >= w.dy;

      case PoseFormCheckType.ankleAboveShoulder:
        final a = frame.primaryAnklePos;
        final s = frame.primaryShoulderPos;
        if (a == null || s == null) return rule.requireVisibility;
        return a.dy >= s.dy;

      case PoseFormCheckType.ankleAboveHip:
        final a = frame.primaryAnklePos;
        final h = frame.primaryHipPos;
        if (a == null || h == null) return rule.requireVisibility;
        return a.dy >= h.dy;

      case PoseFormCheckType.shoulderAndAnkleAboveHip:
        final s = frame.primaryShoulderPos;
        final h = frame.primaryHipPos;
        final a = frame.primaryAnklePos;
        if (s == null || h == null || a == null) return rule.requireVisibility;
        return s.dy >= h.dy || a.dy >= h.dy;

      case PoseFormCheckType.wristDistanceRatioMax:
        final ratio = frame.wristDistanceRatio;
        if (ratio == null) return rule.requireVisibility;
        return rule.max != null && ratio > rule.max!;

      case PoseFormCheckType.ankleDistanceRatioMin:
        final ratio = frame.ankleDistanceRatio;
        if (ratio == null) return rule.requireVisibility;
        return rule.min != null && ratio < rule.min!;

      case PoseFormCheckType.hipNearShoulderX:
        final ratio = frame.hipShoulderXRatio;
        if (ratio == null) return rule.requireVisibility;
        return rule.max != null && ratio > rule.max!;

      case PoseFormCheckType.elbowUnderShoulder:
        final ratio = frame.elbowShoulderXRatio;
        if (ratio == null) return rule.requireVisibility;
        return rule.max != null && ratio > rule.max!;
    }
  }

  static String formatViolationMessage(
    PoseFormRule rule,
    PoseFrameSnapshot frame,
  ) {
    final signal = rule.signal;
    if (signal != null) {
      final value = frame.signalValue(signal);
      if (value != null &&
          signal != PoseMetricSignal.ankleLift &&
          signal != PoseMetricSignal.heelLift) {
        return '${rule.message} (${value.round()}°)';
      }
    }
    return rule.message;
  }
}

/// 1. Bộ máy đếm Rep dùng chung (`dipThenExtend`, `extendThenReturn`, `eccentricDescent`).
class RepEngine {
  int _reps = 0;
  String _stage = 'IDLE';
  bool _hasEnteredTarget = false;
  int _consecutiveTargetFrames = 0;

  // Cho cảnh báo xuống chưa sâu / nửa biên độ (Squat, Dips, Pull-up, Glute Bridge).
  double _minSeenValue = 180.0;
  double _maxSeenValue = 0.0;
  bool _leftPeak = false;
  double _maxSincePeak = 0.0;
  DateTime? _transientWarningUntil;
  String? _transientFaultKey;
  String? _transientMessage;

  // Cho Negative Pull-up (eccentric descent).
  DateTime? _descentStartedAt;

  // Cho Jump Squat & Jumping Jacks (đỉnh nhảy / dang chân).
  double _maxAnkleLiftDuringRep = 0.0;
  double _maxAnkleSpreadDuringRep = 0.0;

  int get reps => _reps;
  String get stage => _stage;

  void reset() {
    _reps = 0;
    _stage = 'IDLE';
    _hasEnteredTarget = false;
    _consecutiveTargetFrames = 0;
    _minSeenValue = 180.0;
    _maxSeenValue = 0.0;
    _leftPeak = false;
    _maxSincePeak = 0.0;
    _transientWarningUntil = null;
    _transientFaultKey = null;
    _transientMessage = null;
    _descentStartedAt = null;
    _maxAnkleLiftDuringRep = 0.0;
    _maxAnkleSpreadDuringRep = 0.0;
  }

  static (String peakStage, String restStage) _stagesFor(
    PoseExerciseConfig config,
  ) {
    if (config.repDirection == RepDirection.eccentricDescent) {
      return ('UP', 'DOWN');
    }
    switch (config.type) {
      case PoseExerciseType.pullup:
      case PoseExerciseType.australianPullup:
      case PoseExerciseType.sitUp:
      case PoseExerciseType.floorLegRaise:
      case PoseExerciseType.hangingLegRaise:
      case PoseExerciseType.gluteBridge:
      case PoseExerciseType.jumpingJacks:
      case PoseExerciseType.calfRaise:
        return ('UP', 'DOWN');
      default:
        return ('DOWN', 'UP');
    }
  }

  PoseEngineOutput process({
    required PoseExerciseConfig config,
    required PoseFrameSnapshot frame,
    required DateTime now,
  }) {
    final target = config.targetThreshold ?? 90.0;
    final reset = config.resetThreshold ?? 155.0;
    final value = frame.signalValue(config.primarySignal);
    final (peakStage, restStage) = _stagesFor(config);

    if (value != null) {
      switch (config.repDirection) {
        case RepDirection.dipThenExtend:
          _stepDipThenExtend(
            config: config,
            value: value,
            target: target,
            reset: reset,
            peakStage: peakStage,
            restStage: restStage,
            frame: frame,
            now: now,
          );
          break;
        case RepDirection.extendThenReturn:
          _stepExtendThenReturn(
            config: config,
            value: value,
            target: target,
            reset: reset,
            peakStage: peakStage,
            restStage: restStage,
            frame: frame,
            now: now,
          );
          break;
        case RepDirection.eccentricDescent:
          _stepEccentricDescent(
            config: config,
            value: value,
            target: target,
            reset: reset,
            peakStage: peakStage,
            restStage: restStage,
            now: now,
          );
          break;
      }
    }

    var isGoodForm = true;
    var status = _stage == peakStage ? config.peakStatus : config.goodStatus;
    String? faultKey;

    final violation = PoseRuleEvaluator.firstViolation(config.rules, frame);
    if (violation != null) {
      isGoodForm = false;
      faultKey = violation.faultKey;
      status = PoseRuleEvaluator.formatViolationMessage(violation, frame);
    } else if (_transientWarningUntil != null &&
        now.isBefore(_transientWarningUntil!) &&
        _transientFaultKey != null &&
        _transientMessage != null) {
      isGoodForm = false;
      faultKey = _transientFaultKey;
      status = _transientMessage!;
    }

    return PoseEngineOutput(
      reps: _reps,
      holdDuration: Duration.zero,
      stage: _stage,
      formStatus: status,
      isGoodForm: isGoodForm,
      faultKey: faultKey,
    );
  }

  void _setTransientWarning({
    required DateTime now,
    required String faultKey,
    required String message,
    int durationMs = 1400,
  }) {
    _transientFaultKey = faultKey;
    _transientMessage = message;
    _transientWarningUntil = now.add(Duration(milliseconds: durationMs));
  }

  void _stepDipThenExtend({
    required PoseExerciseConfig config,
    required double value,
    required double target,
    required double reset,
    required String peakStage,
    required String restStage,
    required PoseFrameSnapshot frame,
    required DateTime now,
  }) {
    if (_hasEnteredTarget && config.requireAnkleJumpLift) {
      _maxAnkleLiftDuringRep = math.max(
        _maxAnkleLiftDuringRep,
        frame.ankleLiftRatio,
      );
    }

    final attempt = config.attemptThreshold;
    if (attempt != null && value < attempt) {
      _minSeenValue = math.min(_minSeenValue, value);
    }

    if (value < target) {
      _consecutiveTargetFrames += 1;
      if (_consecutiveTargetFrames >= config.requiredTargetFrames) {
        // Riêng Pull-up: cảnh báo nửa biên độ nếu quay lại đỉnh trước khi duỗi hết tay.
        if (config.type == PoseExerciseType.pullup &&
            _hasEnteredTarget &&
            _leftPeak &&
            _maxSincePeak < reset) {
          _setTransientWarning(
            now: now,
            faultKey: config.shallowFaultKey ?? 'pullup_half_rep',
            message: config.shallowMessage ?? 'Chưa duỗi hết tay ở điểm dưới',
          );
          _leftPeak = false;
          _maxSincePeak = value;
        }
        _hasEnteredTarget = true;
        _stage = peakStage;
        _transientWarningUntil = null;
        if (config.requireAnkleJumpLift) {
          _maxAnkleLiftDuringRep = frame.ankleLiftRatio;
        }
      }
      return;
    }

    _consecutiveTargetFrames = 0;

    // Pull-up: bắt nửa rep sớm khi đang kéo ngược lên.
    if (config.type == PoseExerciseType.pullup &&
        _hasEnteredTarget &&
        value > 95.0) {
      _leftPeak = true;
      _maxSincePeak = math.max(_maxSincePeak, value);
      if (value < 85.0 && _maxSincePeak < reset) {
        _setTransientWarning(
          now: now,
          faultKey: config.shallowFaultKey ?? 'pullup_half_rep',
          message: config.shallowMessage ?? 'Chưa duỗi hết tay ở điểm dưới',
        );
      }
    }

    // Cảnh báo chưa đủ sâu (Squat / Parallel Bar Dips).
    if (!_hasEnteredTarget &&
        attempt != null &&
        _minSeenValue < attempt &&
        value > _minSeenValue + 14.0 &&
        config.shallowFaultKey != null) {
      final inShallowBand =
          config.shallowBandMin == null ||
          config.shallowBandMax == null ||
          (_minSeenValue >= config.shallowBandMin! &&
              _minSeenValue <= config.shallowBandMax!);
      if (inShallowBand) {
        _setTransientWarning(
          now: now,
          faultKey: config.shallowFaultKey!,
          message: config.shallowMessage ?? 'Xuống chưa đủ sâu',
          durationMs: 1300,
        );
      }
      _minSeenValue = 180.0;
    }

    if (value > reset) {
      if (_hasEnteredTarget) {
        if (config.requireAnkleJumpLift &&
            _maxAnkleLiftDuringRep < config.minAnkleJumpLiftRatio) {
          if (config.jumpFaultKey != null) {
            _setTransientWarning(
              now: now,
              faultKey: config.jumpFaultKey!,
              message: config.jumpMessage ?? 'Bật cao hơn khỏi sàn',
            );
          }
        }
        _reps += 1;
        _hasEnteredTarget = false;
        _leftPeak = false;
        _maxSincePeak = 0.0;
        _maxAnkleLiftDuringRep = 0.0;
      }
      _minSeenValue = 180.0;
      _stage = restStage;
    } else if (_stage == 'IDLE') {
      _stage = restStage;
    }
  }

  void _stepExtendThenReturn({
    required PoseExerciseConfig config,
    required double value,
    required double target,
    required double reset,
    required String peakStage,
    required String restStage,
    required PoseFrameSnapshot frame,
    required DateTime now,
  }) {
    if (config.requireAnkleSpreadOnPeak && value > target * 0.85) {
      final spread = frame.ankleDistanceRatio ?? 0.0;
      _maxAnkleSpreadDuringRep = math.max(_maxAnkleSpreadDuringRep, spread);
    }

    final attempt = config.attemptThreshold;
    if (attempt != null && value > attempt) {
      _maxSeenValue = math.max(_maxSeenValue, value);
    }

    if (value > target) {
      _consecutiveTargetFrames += 1;
      if (_consecutiveTargetFrames >= config.requiredTargetFrames) {
        _hasEnteredTarget = true;
        _stage = peakStage;
        _transientWarningUntil = null;
      }
      return;
    }

    _consecutiveTargetFrames = 0;

    if (!_hasEnteredTarget &&
        attempt != null &&
        _maxSeenValue > attempt &&
        value < _maxSeenValue - 14.0 &&
        config.shallowFaultKey != null) {
      _setTransientWarning(
        now: now,
        faultKey: config.shallowFaultKey!,
        message: config.shallowMessage ?? 'Chưa đạt hết biên độ',
        durationMs: 1300,
      );
      _maxSeenValue = 0.0;
    }

    if (value < reset) {
      if (_hasEnteredTarget) {
        if (config.requireAnkleSpreadOnPeak &&
            _maxAnkleSpreadDuringRep < config.minAnkleSpreadRatio &&
            config.spreadFaultKey != null) {
          _setTransientWarning(
            now: now,
            faultKey: config.spreadFaultKey!,
            message: config.spreadMessage ?? 'Mở rộng hai chân hơn khi bật',
          );
        }
        _reps += 1;
        _hasEnteredTarget = false;
        _maxAnkleSpreadDuringRep = 0.0;
      }
      _maxSeenValue = 0.0;
      _stage = restStage;
    } else if (_stage == 'IDLE') {
      _stage = restStage;
    }
  }

  void _stepEccentricDescent({
    required PoseExerciseConfig config,
    required double value,
    required double target,
    required double reset,
    required String peakStage,
    required String restStage,
    required DateTime now,
  }) {
    if (value < target) {
      _consecutiveTargetFrames += 1;
      if (_consecutiveTargetFrames >= config.requiredTargetFrames) {
        if (!_hasEnteredTarget) {
          _hasEnteredTarget = true;
          _descentStartedAt = now;
        }
        _stage = peakStage;
      }
      return;
    }

    _consecutiveTargetFrames = 0;

    if (value > reset) {
      if (_hasEnteredTarget) {
        final startedAt = _descentStartedAt;
        final minSec = config.minDescentSeconds ?? 3.0;
        final elapsedSec = startedAt == null
            ? minSec
            : now.difference(startedAt).inMilliseconds / 1000.0;

        if (elapsedSec < minSec && config.fastDescentFaultKey != null) {
          _setTransientWarning(
            now: now,
            faultKey: config.fastDescentFaultKey!,
            message:
                '${config.fastDescentMessage ?? 'Hạ quá nhanh'} (${elapsedSec.toStringAsFixed(1)}s)',
            durationMs: 1800,
          );
        } else {
          _transientWarningUntil = null;
        }
        _reps += 1;
        _hasEnteredTarget = false;
        _descentStartedAt = null;
      }
      _stage = restStage;
    } else if (_stage == 'IDLE') {
      _stage = restStage;
    }
  }
}

/// 2. Bộ máy bấm giờ giữ tĩnh dùng chung (`Plank`, `Dead Hang`, `Wall Sit`, `Side Plank`, ...).
class HoldEngine {
  Duration _holdDuration = Duration.zero;
  String _stage = 'IDLE';

  Duration get holdDuration => _holdDuration;
  String get stage => _stage;

  void reset() {
    _holdDuration = Duration.zero;
    _stage = 'IDLE';
  }

  PoseEngineOutput process({
    required PoseExerciseConfig config,
    required PoseFrameSnapshot frame,
    required Duration dt,
  }) {
    if (!frame.hasTorsoVisible) {
      _stage = 'IDLE';
      return PoseEngineOutput(
        reps: 0,
        holdDuration: _holdDuration,
        stage: _stage,
        formStatus: config.visibilityHint,
        isGoodForm: false,
      );
    }

    final abortTilt = config.verticalAbortTiltDeg;
    final tilt = frame.horizonTiltAngle;
    if (abortTilt != null && tilt != null && tilt > abortTilt) {
      _stage = 'IDLE';
      return PoseEngineOutput(
        reps: 0,
        holdDuration: _holdDuration,
        stage: _stage,
        formStatus: config.verticalAbortHint ?? config.visibilityHint,
        isGoodForm: false,
      );
    }

    final violation = PoseRuleEvaluator.firstViolation(
      config.rules,
      frame,
      onlyHoldGates: true,
    );
    if (violation != null) {
      _stage = 'IDLE';
      return PoseEngineOutput(
        reps: 0,
        holdDuration: _holdDuration,
        stage: _stage,
        faultKey: violation.faultKey,
        formStatus: PoseRuleEvaluator.formatViolationMessage(violation, frame),
        isGoodForm: false,
      );
    }

    _stage = 'HOLD';
    _holdDuration += dt;
    return PoseEngineOutput(
      reps: 0,
      holdDuration: _holdDuration,
      stage: _stage,
      formStatus: config.holdGoodStatus,
      isGoodForm: true,
    );
  }
}

/// 3. Bộ máy đếm luân phiên trái / phải (`Mountain Climbers`, `High Knees`).
class AlternatingEngine {
  int _reps = 0;
  String _stage = 'IDLE';
  bool _leftActive = false;
  bool _rightActive = false;

  int get reps => _reps;
  String get stage => _stage;

  void reset() {
    _reps = 0;
    _stage = 'IDLE';
    _leftActive = false;
    _rightActive = false;
  }

  PoseEngineOutput process({
    required PoseExerciseConfig config,
    required PoseFrameSnapshot frame,
  }) {
    final target = config.targetThreshold ?? 95.0;
    final reset = config.resetThreshold ?? 130.0;

    final leftVal = frame.leftHipAngle;
    final rightVal = frame.rightHipAngle;

    var countedThisFrame = false;

    if (leftVal != null) {
      if (!_leftActive && leftVal < target) {
        _leftActive = true;
        _reps += 1;
        _stage = 'UP';
        countedThisFrame = true;
      } else if (_leftActive && leftVal > reset) {
        _leftActive = false;
      }
    }

    if (rightVal != null) {
      if (!_rightActive && rightVal < target) {
        _rightActive = true;
        _reps += 1;
        _stage = 'UP';
        countedThisFrame = true;
      } else if (_rightActive && rightVal > reset) {
        _rightActive = false;
      }
    }

    if (!countedThisFrame && !_leftActive && !_rightActive) {
      _stage = (leftVal != null || rightVal != null) ? 'DOWN' : 'IDLE';
    }

    var isGoodForm = true;
    var status = _stage == 'UP' ? config.peakStatus : config.goodStatus;
    String? faultKey;

    final violation = PoseRuleEvaluator.firstViolation(config.rules, frame);
    if (violation != null) {
      isGoodForm = false;
      faultKey = violation.faultKey;
      status = PoseRuleEvaluator.formatViolationMessage(violation, frame);
    }

    return PoseEngineOutput(
      reps: _reps,
      holdDuration: Duration.zero,
      stage: _stage,
      formStatus: status,
      isGoodForm: isGoodForm,
      faultKey: faultKey,
    );
  }
}
