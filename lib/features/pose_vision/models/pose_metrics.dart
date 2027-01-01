import 'package:flutter/foundation.dart';

/// Các bài tập được hỗ trợ bởi hệ thống nhận diện tư thế thời gian thực (AI Coach).
/// Gồm 30 bài tập căn bản Calisthenics / Bodyweight (Đẩy, Kéo, Chân, Lõi, Cardio)
/// cùng kỹ năng Front Lever (model TFLite riêng).
enum PoseExerciseType {
  // 5 bài gốc — giữ nguyên thứ tự & định danh để tương thích ngược tuyệt đối.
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
  ),

  // Nhóm Đẩy — Push (6 bài mới)
  inclinePushup(
    id: 'ai_pose_incline_pushup',
    title: 'Hít đất tay cao (Incline)',
    shortLabel: 'Incline Push-up',
    category: 'Hít đất & Dip (Push)',
    met: 5.5,
    isHoldBased: false,
  ),
  declinePushup(
    id: 'ai_pose_decline_pushup',
    title: 'Hít đất chân cao (Decline)',
    shortLabel: 'Decline Push-up',
    category: 'Hít đất & Dip (Push)',
    met: 8.5,
    isHoldBased: false,
  ),
  diamondPushup(
    id: 'ai_pose_diamond_pushup',
    title: 'Hít đất kim cương (Diamond)',
    shortLabel: 'Diamond Push-up',
    category: 'Hít đất & Dip (Push)',
    met: 8.2,
    isHoldBased: false,
  ),
  pikePushup(
    id: 'ai_pose_pike_pushup',
    title: 'Hít đất chữ V (Pike)',
    shortLabel: 'Pike Push-up',
    category: 'Hít đất & Dip (Push)',
    met: 7.5,
    isHoldBased: false,
  ),
  parallelBarDips(
    id: 'ai_pose_parallel_bar_dips',
    title: 'Xà kép (Parallel Bar Dips)',
    shortLabel: 'Xà kép (Dips)',
    category: 'Hít đất & Dip (Push)',
    met: 8.5,
    isHoldBased: false,
  ),
  benchDips(
    id: 'ai_pose_bench_dips',
    title: 'Chống đẩy ghế sau (Bench Dips)',
    shortLabel: 'Bench Dips',
    category: 'Hít đất & Dip (Push)',
    met: 5.8,
    isHoldBased: false,
  ),

  // Nhóm Kéo — Pull (4 bài mới)
  australianPullup(
    id: 'ai_pose_australian_pullup',
    title: 'Kéo xà ngang (Australian Pull-up)',
    shortLabel: 'Australian Pull-up',
    category: 'Kéo xà (Pull)',
    met: 6.0,
    isHoldBased: false,
  ),
  deadHang(
    id: 'ai_pose_dead_hang',
    title: 'Treo xà giữ tĩnh (Dead Hang)',
    shortLabel: 'Dead Hang',
    category: 'Kéo xà (Pull)',
    met: 3.8,
    isHoldBased: true,
  ),
  flexedArmHang(
    id: 'ai_pose_flexed_arm_hang',
    title: 'Treo giữ cằm qua xà (Flexed Hang)',
    shortLabel: 'Flexed Arm Hang',
    category: 'Kéo xà (Pull)',
    met: 6.0,
    isHoldBased: true,
  ),
  negativePullup(
    id: 'ai_pose_negative_pullup',
    title: 'Kéo xà hạ chậm (Negative Pull-up)',
    shortLabel: 'Negative Pull-up',
    category: 'Kéo xà (Pull)',
    met: 7.5,
    isHoldBased: false,
  ),

  // Nhóm Thân dưới — Legs (6 bài mới)
  lunges(
    id: 'ai_pose_lunges',
    title: 'Chùng chân (Lunges)',
    shortLabel: 'Lunges',
    category: 'Tập chân (Legs)',
    met: 5.8,
    isHoldBased: false,
  ),
  bulgarianSplitSquat(
    id: 'ai_pose_bulgarian_split_squat',
    title: 'Squat 1 chân kê cao (Bulgarian)',
    shortLabel: 'Bulgarian Squat',
    category: 'Tập chân (Legs)',
    met: 6.8,
    isHoldBased: false,
  ),
  sumoSquat(
    id: 'ai_pose_sumo_squat',
    title: 'Squat chân rộng (Sumo Squat)',
    shortLabel: 'Sumo Squat',
    category: 'Tập chân (Legs)',
    met: 5.5,
    isHoldBased: false,
  ),
  jumpSquat(
    id: 'ai_pose_jump_squat',
    title: 'Squat bật nhảy (Jump Squat)',
    shortLabel: 'Jump Squat',
    category: 'Tập chân (Legs)',
    met: 8.5,
    isHoldBased: false,
  ),
  gluteBridge(
    id: 'ai_pose_glute_bridge',
    title: 'Nâng hông nằm sàn (Glute Bridge)',
    shortLabel: 'Glute Bridge',
    category: 'Tập chân (Legs)',
    met: 3.8,
    isHoldBased: false,
  ),
  wallSit(
    id: 'ai_pose_wall_sit',
    title: 'Ngồi dựa tường (Wall Sit)',
    shortLabel: 'Wall Sit',
    category: 'Tập chân (Legs)',
    met: 4.5,
    isHoldBased: true,
  ),

  // Nhóm Cơ lõi — Core (6 bài mới)
  sidePlank(
    id: 'ai_pose_side_plank',
    title: 'Plank nghiêng (Side Plank)',
    shortLabel: 'Side Plank',
    category: 'Gập bụng (Core)',
    met: 4.0,
    isHoldBased: true,
  ),
  hollowBodyHold(
    id: 'ai_pose_hollow_body_hold',
    title: 'Gồng bụng thuyền (Hollow Body)',
    shortLabel: 'Hollow Body',
    category: 'Gập bụng (Core)',
    met: 4.5,
    isHoldBased: true,
  ),
  supermanHold(
    id: 'ai_pose_superman_hold',
    title: 'Nằm sấp nâng tay chân (Superman)',
    shortLabel: 'Superman Hold',
    category: 'Gập bụng (Core)',
    met: 3.5,
    isHoldBased: true,
  ),
  sitUp(
    id: 'ai_pose_sit_up',
    title: 'Gập bụng (Sit-up / Crunch)',
    shortLabel: 'Sit-up',
    category: 'Gập bụng (Core)',
    met: 4.8,
    isHoldBased: false,
  ),
  floorLegRaise(
    id: 'ai_pose_floor_leg_raise',
    title: 'Nằm nâng chân (Floor Leg Raise)',
    shortLabel: 'Leg Raise',
    category: 'Gập bụng (Core)',
    met: 4.5,
    isHoldBased: false,
  ),
  hangingLegRaise(
    id: 'ai_pose_hanging_leg_raise',
    title: 'Treo xà nâng chân (Hanging Raise)',
    shortLabel: 'Hanging Raise',
    category: 'Gập bụng (Core)',
    met: 6.5,
    isHoldBased: false,
  ),

  // Nhóm Cardio & Toàn thân — Conditioning (4 bài mới)
  jumpingJacks(
    id: 'ai_pose_jumping_jacks',
    title: 'Bật nhảy dang tay chân (Jumping Jacks)',
    shortLabel: 'Jumping Jacks',
    category: 'Cardio & Toàn thân',
    met: 8.0,
    isHoldBased: false,
  ),
  mountainClimbers(
    id: 'ai_pose_mountain_climbers',
    title: 'Leo núi (Mountain Climbers)',
    shortLabel: 'Mountain Climbers',
    category: 'Cardio & Toàn thân',
    met: 8.0,
    isHoldBased: false,
  ),
  highKnees(
    id: 'ai_pose_high_knees',
    title: 'Chạy nâng cao đùi (High Knees)',
    shortLabel: 'High Knees',
    category: 'Cardio & Toàn thân',
    met: 8.2,
    isHoldBased: false,
  ),
  calfRaise(
    id: 'ai_pose_calf_raise',
    title: 'Nhón bắp chân (Calf Raise)',
    shortLabel: 'Calf Raise',
    category: 'Cardio & Toàn thân',
    met: 3.5,
    isHoldBased: false,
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

  /// Nhãn và giá trị của tín hiệu góc/độ nâng chính đang hiển thị trên HUD & khung xương.
  final String primaryAngleLabel;
  final double primaryAngleValue;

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
    this.primaryAngleLabel = '',
    this.primaryAngleValue = 0.0,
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
      primaryAngleLabel: '',
      primaryAngleValue: 0.0,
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
    String? primaryAngleLabel,
    double? primaryAngleValue,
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
      primaryAngleLabel: primaryAngleLabel ?? this.primaryAngleLabel,
      primaryAngleValue: primaryAngleValue ?? this.primaryAngleValue,
      faultKey: clearFaultKey ? null : (faultKey ?? this.faultKey),
      features12: features12 ?? this.features12,
      formStatus: formStatus ?? this.formStatus,
      isGoodForm: isGoodForm ?? this.isGoodForm,
      formConfidence: formConfidence ?? this.formConfidence,
      fps: fps ?? this.fps,
    );
  }
}
