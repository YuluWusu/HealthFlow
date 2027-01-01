import 'package:flutter/foundation.dart';

import 'pose_metrics.dart';

/// Nhóm bài tập hiển thị trong bộ lọc Camera nhận diện tư thế.
enum PoseExerciseGroup {
  push('Đẩy'),
  pull('Kéo'),
  legs('Chân'),
  core('Lõi'),
  conditioning('Cardio'),
  skill('Kỹ năng');

  const PoseExerciseGroup(this.label);
  final String label;
}

/// Góc đặt camera khuyến nghị cho từng bài tập.
enum PoseCameraAngle {
  side90('Ngang 90°'),
  diagonal45('Chéo 45°'),
  front('Chính diện'),
  sideOrFront('Ngang 90° / Chính diện');

  const PoseCameraAngle(this.label);
  final String label;
}

/// Bộ máy xử lý lõi dùng chung (Data-Driven Config).
enum PoseEngineKind {
  /// Đếm nhịp đơn (xuống-lên, mở-đóng, hoặc hạ chậm eccentric).
  rep,

  /// Bấm giờ giữ tĩnh khi thỏa mãn mọi điều kiện góc & vị trí.
  hold,

  /// Đếm luân phiên trái / phải (Mountain Climbers, High Knees).
  alternating,

  /// Luồng riêng cho Front Lever (TFLite 5 nhãn).
  frontLeverModel,
}

/// Tín hiệu sinh cơ học được trích xuất từ khung xương ML Kit mỗi frame.
enum PoseMetricSignal {
  elbow('Khuỷu'),
  knee('Gối'),
  hip('Hông'),
  bodyLine('Thân'),
  shoulder('Vai'),
  horizonTilt('Nghiêng'),
  ankleLift('Bật'),
  heelLift('Gót');

  const PoseMetricSignal(this.shortLabel);
  final String shortLabel;
}

/// Chiều chuyển động để xác định 1 chu kỳ Rep.
enum RepDirection {
  /// Giảm dưới `targetThreshold` (giữ `requiredTargetFrames`) rồi tăng trên `resetThreshold` -> +1 rep.
  dipThenExtend,

  /// Tăng trên `targetThreshold` (giữ `requiredTargetFrames`) rồi giảm dưới `resetThreshold` -> +1 rep.
  extendThenReturn,

  /// Bắt đầu ở đỉnh (`< targetThreshold`), hạ chậm xuống `> resetThreshold` -> +1 rep.
  /// Nếu thời gian hạ < `minDescentSeconds` sẽ phát cảnh báo hạ quá nhanh.
  eccentricDescent,
}

/// Loại kiểm tra quy tắc tư thế.
enum PoseFormCheckType {
  /// Lỗi nếu `signal < min`.
  minValue,

  /// Lỗi nếu `signal > max`.
  maxValue,

  /// Lỗi nếu `signal < min || signal > max`.
  range,

  /// Lỗi nếu cổ tay không cao hơn vai (`wrist.y >= shoulder.y`).
  wristAboveShoulder,

  /// Lỗi nếu mũi/cằm không cao hơn cổ tay (`nose.y >= wrist.y`).
  noseAboveWrist,

  /// Lỗi nếu cổ chân không cao hơn vai (`ankle.y >= shoulder.y`).
  ankleAboveShoulder,

  /// Lỗi nếu cổ chân không cao hơn hông (`ankle.y >= hip.y`).
  ankleAboveHip,

  /// Lỗi nếu vai hoặc cổ chân không cao hơn hông (Superman Hold).
  shoulderAndAnkleAboveHip,

  /// Lỗi nếu khoảng cách 2 cổ tay > `max * shoulderWidth` (Diamond Push-up).
  wristDistanceRatioMax,

  /// Lỗi nếu khoảng cách 2 cổ chân < `min * shoulderWidth` (Sumo Squat).
  ankleDistanceRatioMin,

  /// Lỗi nếu hông lệch trục vai quá xa theo phương ngang (`|hip.x - shoulder.x| / torsoLen > max`).
  hipNearShoulderX,

  /// Lỗi nếu khuỷu chống lệch trục vai quá xa theo phương ngang (`|elbow.x - shoulder.x| / torsoLen > max`).
  elbowUnderShoulder,
}

/// Một quy tắc kiểm tra form bất biến gắn với bài tập.
@immutable
class PoseFormRule {
  const PoseFormRule({
    required this.checkType,
    required this.faultKey,
    required this.message,
    required this.voicePhrase,
    this.signal,
    this.min,
    this.max,
    this.isSevere = false,
    this.requireVisibility = false,
    this.holdGate = true,
  });

  final PoseFormCheckType checkType;
  final PoseMetricSignal? signal;
  final double? min;
  final double? max;
  final String faultKey;
  final String message;
  final String voicePhrase;
  final bool isSevere;

  /// Nếu true và không đo được tín hiệu này trong frame thì coi là không đạt (chủ yếu dùng cho HoldEngine).
  final bool requireVisibility;

  /// Với HoldEngine, quy tắc vi phạm có tạm dừng cộng giờ giữ chuẩn hay không.
  final bool holdGate;
}

/// Cấu hình đầy đủ (Data-Driven) cho một bài tập trong Camera nhận diện tư thế.
@immutable
class PoseExerciseConfig {
  const PoseExerciseConfig({
    required this.type,
    required this.group,
    required this.cameraAngle,
    required this.engineKind,
    required this.primarySignal,
    required this.secondarySignal,
    required this.visibilityHint,
    this.targetThreshold,
    this.resetThreshold,
    this.attemptThreshold,
    this.shallowBandMin,
    this.shallowBandMax,
    this.requiredTargetFrames = 2,
    this.repDirection = RepDirection.dipThenExtend,
    this.minDescentSeconds,
    this.requireAnkleJumpLift = false,
    this.minAnkleJumpLiftRatio = 0.06,
    this.requireAnkleSpreadOnPeak = false,
    this.minAnkleSpreadRatio = 1.25,
    this.verticalAbortTiltDeg,
    this.verticalAbortHint,
    this.goodStatus = 'Tư thế ổn định',
    this.peakStatus = 'Đỉnh tốt',
    this.holdGoodStatus = 'Chuẩn form',
    this.shallowFaultKey,
    this.shallowMessage,
    this.shallowVoicePhrase,
    this.fastDescentFaultKey,
    this.fastDescentMessage,
    this.fastDescentVoicePhrase,
    this.jumpFaultKey,
    this.jumpMessage,
    this.jumpVoicePhrase,
    this.spreadFaultKey,
    this.spreadMessage,
    this.spreadVoicePhrase,
    this.usePushupEvaluator = false,
    this.rules = const <PoseFormRule>[],
  });

  final PoseExerciseType type;
  final PoseExerciseGroup group;
  final PoseCameraAngle cameraAngle;
  final PoseEngineKind engineKind;
  final PoseMetricSignal primarySignal;
  final PoseMetricSignal secondarySignal;
  final String visibilityHint;

  // Tham số RepEngine & AlternatingEngine.
  final double? targetThreshold;
  final double? resetThreshold;
  final double? attemptThreshold;
  final double? shallowBandMin;
  final double? shallowBandMax;
  final int requiredTargetFrames;
  final RepDirection repDirection;
  final double? minDescentSeconds;
  final bool requireAnkleJumpLift;
  final double minAnkleJumpLiftRatio;
  final bool requireAnkleSpreadOnPeak;
  final double minAnkleSpreadRatio;

  // Tham số HoldEngine (ví dụ Plank từ chối đếm khi đang đứng thẳng).
  final double? verticalAbortTiltDeg;
  final String? verticalAbortHint;

  // Nhãn phản hồi & câu nhắc lỗi chuyển pha.
  final String goodStatus;
  final String peakStatus;
  final String holdGoodStatus;
  final String? shallowFaultKey;
  final String? shallowMessage;
  final String? shallowVoicePhrase;
  final String? fastDescentFaultKey;
  final String? fastDescentMessage;
  final String? fastDescentVoicePhrase;
  final String? jumpFaultKey;
  final String? jumpMessage;
  final String? jumpVoicePhrase;
  final String? spreadFaultKey;
  final String? spreadMessage;
  final String? spreadVoicePhrase;

  /// Bảo toàn tích hợp `FormEvaluator` cho bài Push-up gốc.
  final bool usePushupEvaluator;

  final List<PoseFormRule> rules;

  /// Nhãn ngắn chế độ tập hiển thị trong picker.
  String get modeLabel => switch (engineKind) {
    PoseEngineKind.rep =>
      repDirection == RepDirection.eccentricDescent ? 'Rep + Giây' : 'Rep',
    PoseEngineKind.hold => 'Hold',
    PoseEngineKind.alternating => 'Luân phiên',
    PoseEngineKind.frontLeverModel => 'Hold · AI',
  };
}
