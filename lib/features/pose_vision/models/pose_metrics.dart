import 'package:flutter/foundation.dart';

/// Các bài tập được hỗ trợ bởi hệ thống nhận diện tư thế thời gian thực (AI Coach).
/// Tập trung các bài tập căn bản phổ thông (Hít đất, Squat, Kéo xà, Plank) cùng kỹ năng Front Lever.
enum PoseExerciseType {
  pushup(
    id: 'ai_pose_pushup',
    title: 'Hít đất (Push-up)',
    shortLabel: 'Hít đất',
    category: 'Hít đất & Dip (Push)',
    met: 8.0,
    isHoldBased: false,
  ),
  squat(
    id: 'ai_pose_squat',
    title: 'Squat',
    shortLabel: 'Squat',
    category: 'Tập chân (Legs)',
    met: 5.5,
    isHoldBased: false,
  ),
  pullup(
    id: 'ai_pose_pullup',
    title: 'Kéo xà đơn',
    shortLabel: 'Kéo xà',
    category: 'Kéo xà (Pull)',
    met: 8.5,
    isHoldBased: false,
  ),
  plank(
    id: 'ai_pose_plank',
    title: 'Plank',
    shortLabel: 'Plank',
    category: 'Gập bụng (Core)',
    met: 4.0,
    isHoldBased: true,
  ),
  frontLever(
    id: 'ai_pose_front_lever',
    title: 'Front Lever',
    shortLabel: 'Front Lever',
    category: 'Kỹ năng',
    met: 8.8,
    isHoldBased: true,
  );

  const PoseExerciseType({
    required this.id,
    required this.title,
    required this.shortLabel,
    required this.category,
    required this.met,
    required this.isHoldBased,
  });

  final String id;
  final String title;
  final String shortLabel;
  final String category;
  final double met;
  final bool isHoldBased;
}

/// Bản chụp bất biến (immutable) toàn bộ chỉ số sinh cơ học và trạng thái bài tập
/// tại một khung hình (frame) camera.
@immutable
class PoseMetrics {
  final int reps;
  final Duration holdDuration;

  /// Pha chuyển động hiện tại: `UP`, `DOWN`, `HOLD`, hoặc `IDLE`.
  final String stage;

  /// Góc khuỷu tay đã làm mượt EMA (`0°..180°`).
  final double elbowAngle;

  /// Góc đường thẳng cơ thể Vai – Hông – Cổ chân (`0°..180°`).
  final double bodyLineAngle;

  /// Góc nghiêng trục Vai – Hông so với phương ngang (`0°` là song song mặt đất, `90°` là thẳng đứng).
  final double horizonTiltAngle;

  /// Góc khớp gối đã làm mượt EMA (`0°..180°`), dùng cho bài tập Squat.
  final double kneeAngle;

  /// Mã lỗi tư thế chuẩn hóa dùng cho dịch vụ nhắc giọng nói Offline.
  final String? faultKey;

  /// Vector 12 đặc trưng đầu vào khớp 1-1 với `scripts/pose_features.py`:
  /// - `0..7`: `[elbowL, elbowR, shoulderL, shoulderR, hipL, hipR, kneeL, kneeR]` chuẩn hóa `[0..1]`
  /// - `8..11`: `[torso_tilt_sin, leg_tilt_sin, body_tilt_sin, hip_sag_ratio]` có dấu trong `[-1..1]`
  final List<double> features12;

  final String formStatus;
  final bool isGoodForm;

  /// Độ tin cậy của nhãn phân loại tư thế từ model (`0.0..1.0`).
  final double formConfidence;

  final double fps;

  const PoseMetrics({
    required this.reps,
    required this.holdDuration,
    required this.stage,
    required this.elbowAngle,
    required this.bodyLineAngle,
    required this.horizonTiltAngle,
    this.kneeAngle = 0.0,
    this.faultKey,
    required this.features12,
    required this.formStatus,
    required this.isGoodForm,
    required this.formConfidence,
    required this.fps,
  });

  static const List<double> zeroFeatures12 = <double>[
    0.0,
    0.0,
    0.0,
    0.0,
    0.0,
    0.0,
    0.0,
    0.0,
    0.0,
    0.0,
    0.0,
    0.0,
  ];

  factory PoseMetrics.initial({
    String formStatus = 'Đưa toàn bộ cơ thể vào khung hình',
  }) {
    return PoseMetrics(
      reps: 0,
      holdDuration: Duration.zero,
      stage: 'IDLE',
      elbowAngle: 0.0,
      bodyLineAngle: 0.0,
      horizonTiltAngle: 0.0,
      kneeAngle: 0.0,
      faultKey: null,
      features12: zeroFeatures12,
      formStatus: formStatus,
      isGoodForm: true,
      formConfidence: 0.0,
      fps: 0.0,
    );
  }

  /// Định dạng thời gian giữ tĩnh dạng `MM:SS.d` (ví dụ `00:12.4`).
  String get formattedHoldTime {
    final totalTenths = (holdDuration.inMilliseconds ~/ 100).clamp(0, 359999);
    final tenths = totalTenths % 10;
    final totalSeconds = totalTenths ~/ 10;
    final minutes = (totalSeconds ~/ 60).toString().padLeft(2, '0');
    final seconds = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds.$tenths';
  }

  /// Nhãn hiển thị kèm `%` độ tin cậy trên HUD (ví dụ `Chuẩn form • 94%`).
  String get formattedFormBadge {
    if (formConfidence > 0.0 && formStatus != 'Sẵn sàng nạp model AI') {
      final pct = (formConfidence * 100.0).round().clamp(0, 100);
      return '$formStatus • $pct%';
    }
    return formStatus;
  }

  bool get hasProgress => reps >= 1 || holdDuration.inMilliseconds >= 500;

  PoseMetrics copyWith({
    int? reps,
    Duration? holdDuration,
    String? stage,
    double? elbowAngle,
    double? bodyLineAngle,
    double? horizonTiltAngle,
    double? kneeAngle,
    String? faultKey,
    bool clearFaultKey = false,
    List<double>? features12,
    String? formStatus,
    bool? isGoodForm,
    double? formConfidence,
    double? fps,
  }) {
    return PoseMetrics(
      reps: reps ?? this.reps,
      holdDuration: holdDuration ?? this.holdDuration,
      stage: stage ?? this.stage,
      elbowAngle: elbowAngle ?? this.elbowAngle,
      bodyLineAngle: bodyLineAngle ?? this.bodyLineAngle,
      horizonTiltAngle: horizonTiltAngle ?? this.horizonTiltAngle,
      kneeAngle: kneeAngle ?? this.kneeAngle,
      faultKey: clearFaultKey ? null : (faultKey ?? this.faultKey),
      features12: features12 ?? this.features12,
      formStatus: formStatus ?? this.formStatus,
      isGoodForm: isGoodForm ?? this.isGoodForm,
      formConfidence: formConfidence ?? this.formConfidence,
      fps: fps ?? this.fps,
    );
  }
}
