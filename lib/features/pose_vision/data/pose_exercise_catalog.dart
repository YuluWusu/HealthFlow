import '../models/pose_exercise_config.dart';
import '../models/pose_metrics.dart';

/// Danh mục cấu hình hướng dữ liệu (Data-Driven) cho toàn bộ 31 bài tập Camera:
/// - 30 bài cơ bản Calisthenics / Bodyweight (Đẩy, Kéo, Chân, Lõi, Cardio) dùng 3 engine lõi.
/// - 1 kỹ năng Front Lever dùng mô hình `front_lever_form.tflite` (5 nhãn).
class PoseExerciseCatalog {
  const PoseExerciseCatalog._();

  static const List<PoseExerciseType> featuredQuickTypes = <PoseExerciseType>[
    PoseExerciseType.pushup,
    PoseExerciseType.squat,
    PoseExerciseType.pullup,
    PoseExerciseType.plank,
    PoseExerciseType.frontLever,
  ];

  static const List<PoseExerciseConfig> allConfigs = <PoseExerciseConfig>[
    // ── NHÓM ĐẨY — PUSH (7) ────────────────────────────────────────────────────
    PoseExerciseConfig(
      type: PoseExerciseType.pushup,
      group: PoseExerciseGroup.push,
      cameraAngle: PoseCameraAngle.side90,
      engineKind: PoseEngineKind.rep,
      primarySignal: PoseMetricSignal.elbow,
      secondarySignal: PoseMetricSignal.bodyLine,
      visibilityHint: 'Đặt camera thấy rõ Vai - Khuỷu - Hông',
      targetThreshold: 85.0,
      resetThreshold: 155.0,
      requiredTargetFrames: 2,
      usePushupEvaluator: true,
      rules: <PoseFormRule>[
        PoseFormRule(
          checkType: PoseFormCheckType.minValue,
          signal: PoseMetricSignal.bodyLine,
          min: 150.0,
          faultKey: 'pushup_hip',
          message: 'Võng/nhô hông — siết chặt bụng',
          voicePhrase: 'Siết bụng, thẳng lưng!',
          isSevere: true,
        ),
      ],
    ),
    PoseExerciseConfig(
      type: PoseExerciseType.inclinePushup,
      group: PoseExerciseGroup.push,
      cameraAngle: PoseCameraAngle.side90,
      engineKind: PoseEngineKind.rep,
      primarySignal: PoseMetricSignal.elbow,
      secondarySignal: PoseMetricSignal.bodyLine,
      visibilityHint: 'Đặt camera ngang thấy rõ Vai - Hông - Cổ chân',
      targetThreshold: 90.0,
      resetThreshold: 155.0,
      requiredTargetFrames: 2,
      rules: <PoseFormRule>[
        PoseFormRule(
          checkType: PoseFormCheckType.minValue,
          signal: PoseMetricSignal.bodyLine,
          min: 160.0,
          faultKey: 'incline_pushup_back',
          message: 'Giữ thẳng lưng Vai–Hông–Cổ chân (> 160°)',
          voicePhrase: 'Siết bụng, thẳng lưng!',
          isSevere: true,
        ),
      ],
    ),
    PoseExerciseConfig(
      type: PoseExerciseType.declinePushup,
      group: PoseExerciseGroup.push,
      cameraAngle: PoseCameraAngle.side90,
      engineKind: PoseEngineKind.rep,
      primarySignal: PoseMetricSignal.elbow,
      secondarySignal: PoseMetricSignal.bodyLine,
      visibilityHint: 'Đặt camera ngang thấy rõ chân kê cao và vai',
      targetThreshold: 90.0,
      resetThreshold: 155.0,
      requiredTargetFrames: 2,
      rules: <PoseFormRule>[
        PoseFormRule(
          checkType: PoseFormCheckType.minValue,
          signal: PoseMetricSignal.bodyLine,
          min: 160.0,
          faultKey: 'decline_pushup_back',
          message: 'Võng/nhô hông — giữ thẳng thân (> 160°)',
          voicePhrase: 'Siết bụng, khóa hông!',
          isSevere: true,
        ),
        PoseFormRule(
          checkType: PoseFormCheckType.ankleAboveShoulder,
          faultKey: 'decline_pushup_feet',
          message: 'Đặt cổ chân cao hơn vai',
          voicePhrase: 'Nâng chân cao hơn!',
        ),
      ],
    ),
    PoseExerciseConfig(
      type: PoseExerciseType.diamondPushup,
      group: PoseExerciseGroup.push,
      cameraAngle: PoseCameraAngle.diagonal45,
      engineKind: PoseEngineKind.rep,
      primarySignal: PoseMetricSignal.elbow,
      secondarySignal: PoseMetricSignal.bodyLine,
      visibilityHint: 'Đặt camera chéo 45° thấy rõ hai tay & thân người',
      targetThreshold: 90.0,
      resetThreshold: 155.0,
      requiredTargetFrames: 2,
      rules: <PoseFormRule>[
        PoseFormRule(
          checkType: PoseFormCheckType.wristDistanceRatioMax,
          max: 0.4,
          faultKey: 'diamond_pushup_hands',
          message: 'Thu hẹp 2 bàn tay tạo hình kim cương',
          voicePhrase: 'Khép tay lại chút!',
        ),
        PoseFormRule(
          checkType: PoseFormCheckType.minValue,
          signal: PoseMetricSignal.bodyLine,
          min: 155.0,
          faultKey: 'pushup_hip',
          message: 'Võng/nhô hông — siết chặt bụng',
          voicePhrase: 'Siết bụng, thẳng lưng!',
          isSevere: true,
        ),
      ],
    ),
    PoseExerciseConfig(
      type: PoseExerciseType.pikePushup,
      group: PoseExerciseGroup.push,
      cameraAngle: PoseCameraAngle.side90,
      engineKind: PoseEngineKind.rep,
      primarySignal: PoseMetricSignal.elbow,
      secondarySignal: PoseMetricSignal.hip,
      visibilityHint: 'Đặt camera ngang thấy rõ dáng chữ V & gối',
      targetThreshold: 90.0,
      resetThreshold: 155.0,
      requiredTargetFrames: 2,
      rules: <PoseFormRule>[
        PoseFormRule(
          checkType: PoseFormCheckType.range,
          signal: PoseMetricSignal.hip,
          min: 65.0,
          max: 120.0,
          faultKey: 'pike_pushup_hip',
          message: 'Giữ dáng chữ V (góc hông 65°–120°)',
          voicePhrase: 'Đẩy hông lên cao!',
        ),
        PoseFormRule(
          checkType: PoseFormCheckType.minValue,
          signal: PoseMetricSignal.knee,
          min: 155.0,
          faultKey: 'pike_pushup_knee',
          message: 'Duỗi thẳng gối (> 155°)',
          voicePhrase: 'Thẳng gối ra!',
        ),
      ],
    ),
    PoseExerciseConfig(
      type: PoseExerciseType.parallelBarDips,
      group: PoseExerciseGroup.push,
      cameraAngle: PoseCameraAngle.side90,
      engineKind: PoseEngineKind.rep,
      primarySignal: PoseMetricSignal.elbow,
      secondarySignal: PoseMetricSignal.bodyLine,
      visibilityHint: 'Đặt camera ngang thấy rõ Vai - Khuỷu - Hông',
      targetThreshold: 90.0,
      resetThreshold: 160.0,
      attemptThreshold: 125.0,
      shallowBandMin: 100.0,
      shallowBandMax: 125.0,
      requiredTargetFrames: 2,
      shallowFaultKey: 'dips_shallow',
      shallowMessage: 'Xuống chưa đủ sâu (khuỷu < 90°)',
      shallowVoicePhrase: 'Hạ vai sâu hơn!',
    ),
    PoseExerciseConfig(
      type: PoseExerciseType.benchDips,
      group: PoseExerciseGroup.push,
      cameraAngle: PoseCameraAngle.side90,
      engineKind: PoseEngineKind.rep,
      primarySignal: PoseMetricSignal.elbow,
      secondarySignal: PoseMetricSignal.hip,
      visibilityHint: 'Đặt camera ngang thấy rõ Vai - Khuỷu - Hông',
      targetThreshold: 95.0,
      resetThreshold: 160.0,
      requiredTargetFrames: 2,
      rules: <PoseFormRule>[
        PoseFormRule(
          checkType: PoseFormCheckType.hipNearShoulderX,
          max: 0.75,
          faultKey: 'bench_dips_hip',
          message: 'Giữ hông sát ghế, không trượt quá xa vai',
          voicePhrase: 'Giữ hông sát ghế!',
        ),
      ],
    ),

    // ── NHÓM KÉO — PULL (5) ────────────────────────────────────────────────────
    PoseExerciseConfig(
      type: PoseExerciseType.pullup,
      group: PoseExerciseGroup.pull,
      cameraAngle: PoseCameraAngle.sideOrFront,
      engineKind: PoseEngineKind.rep,
      primarySignal: PoseMetricSignal.elbow,
      secondarySignal: PoseMetricSignal.bodyLine,
      visibilityHint: 'Đặt camera thấy rõ Vai - Khuỷu - Hông',
      targetThreshold: 75.0,
      resetThreshold: 155.0,
      requiredTargetFrames: 2,
      peakStatus: 'Đỉnh kéo tốt',
      shallowFaultKey: 'pullup_half_rep',
      shallowMessage: 'Chưa duỗi hết tay (> 155°) ở điểm dưới',
      shallowVoicePhrase: 'Duỗi thẳng tay xuống!',
      rules: <PoseFormRule>[
        PoseFormRule(
          checkType: PoseFormCheckType.minValue,
          signal: PoseMetricSignal.horizonTilt,
          min: 68.0,
          faultKey: 'pullup_swing',
          message: 'Lắc người — giữ thân ổn định',
          voicePhrase: 'Giữ thân ổn định!',
          isSevere: true,
        ),
        PoseFormRule(
          checkType: PoseFormCheckType.minValue,
          signal: PoseMetricSignal.bodyLine,
          min: 142.0,
          faultKey: 'pullup_swing',
          message: 'Lắc người — giữ thân ổn định',
          voicePhrase: 'Giữ thân ổn định!',
          isSevere: true,
        ),
      ],
    ),
    PoseExerciseConfig(
      type: PoseExerciseType.australianPullup,
      group: PoseExerciseGroup.pull,
      cameraAngle: PoseCameraAngle.side90,
      engineKind: PoseEngineKind.rep,
      primarySignal: PoseMetricSignal.elbow,
      secondarySignal: PoseMetricSignal.bodyLine,
      visibilityHint: 'Đặt camera ngang thấy rõ thân người & thanh xà',
      targetThreshold: 85.0,
      resetThreshold: 155.0,
      requiredTargetFrames: 2,
      peakStatus: 'Chạm ngực tốt',
      rules: <PoseFormRule>[
        PoseFormRule(
          checkType: PoseFormCheckType.minValue,
          signal: PoseMetricSignal.bodyLine,
          min: 160.0,
          faultKey: 'aus_pullup_body',
          message: 'Giữ thẳng thân Vai–Hông–Cổ chân (> 160°)',
          voicePhrase: 'Siết mông, thẳng thân!',
          isSevere: true,
        ),
      ],
    ),
    PoseExerciseConfig(
      type: PoseExerciseType.deadHang,
      group: PoseExerciseGroup.pull,
      cameraAngle: PoseCameraAngle.sideOrFront,
      engineKind: PoseEngineKind.hold,
      primarySignal: PoseMetricSignal.elbow,
      secondarySignal: PoseMetricSignal.bodyLine,
      visibilityHint: 'Đặt camera thấy rõ cổ tay trên xà & khuỷu tay',
      holdGoodStatus: 'Treo xà chuẩn form',
      rules: <PoseFormRule>[
        PoseFormRule(
          checkType: PoseFormCheckType.wristAboveShoulder,
          faultKey: 'dead_hang_grip',
          message: 'Treo hai tay cao hơn vai',
          voicePhrase: 'Nắm xà treo người!',
          requireVisibility: true,
        ),
        PoseFormRule(
          checkType: PoseFormCheckType.minValue,
          signal: PoseMetricSignal.elbow,
          min: 165.0,
          faultKey: 'dead_hang_arms',
          message: 'Khóa thẳng khuỷu tay (> 165°)',
          voicePhrase: 'Duỗi thẳng tay ra!',
          requireVisibility: true,
        ),
      ],
    ),
    PoseExerciseConfig(
      type: PoseExerciseType.flexedArmHang,
      group: PoseExerciseGroup.pull,
      cameraAngle: PoseCameraAngle.sideOrFront,
      engineKind: PoseEngineKind.hold,
      primarySignal: PoseMetricSignal.elbow,
      secondarySignal: PoseMetricSignal.horizonTilt,
      visibilityHint: 'Đặt camera thấy rõ cằm/mũi, cổ tay và khuỷu',
      holdGoodStatus: 'Giữ cằm qua xà tốt',
      rules: <PoseFormRule>[
        PoseFormRule(
          checkType: PoseFormCheckType.maxValue,
          signal: PoseMetricSignal.elbow,
          max: 90.0,
          faultKey: 'flexed_hang_elbow',
          message: 'Gập khuỷu tay dưới 90°',
          voicePhrase: 'Giữ tay gập chặt!',
          requireVisibility: true,
        ),
        PoseFormRule(
          checkType: PoseFormCheckType.noseAboveWrist,
          faultKey: 'flexed_hang_chin',
          message: 'Giữ cằm cao hơn thanh xà',
          voicePhrase: 'Giữ cằm qua xà!',
          requireVisibility: true,
        ),
      ],
    ),
    PoseExerciseConfig(
      type: PoseExerciseType.negativePullup,
      group: PoseExerciseGroup.pull,
      cameraAngle: PoseCameraAngle.sideOrFront,
      engineKind: PoseEngineKind.rep,
      repDirection: RepDirection.eccentricDescent,
      primarySignal: PoseMetricSignal.elbow,
      secondarySignal: PoseMetricSignal.bodyLine,
      visibilityHint: 'Đặt camera thấy rõ Vai - Khuỷu - Hông',
      targetThreshold: 80.0,
      resetThreshold: 160.0,
      requiredTargetFrames: 2,
      minDescentSeconds: 3.0,
      peakStatus: 'Bắt đầu hạ chậm',
      goodStatus: 'Hạ chậm có kiểm soát',
      fastDescentFaultKey: 'negative_pullup_fast',
      fastDescentMessage: 'Hạ quá nhanh (< 3 giây) — kiểm soát nhịp xuống',
      fastDescentVoicePhrase: 'Hạ chậm lại!',
    ),

    // ── NHÓM THÂN DƯỚI — LEGS (7) ──────────────────────────────────────────────
    PoseExerciseConfig(
      type: PoseExerciseType.squat,
      group: PoseExerciseGroup.legs,
      cameraAngle: PoseCameraAngle.side90,
      engineKind: PoseEngineKind.rep,
      primarySignal: PoseMetricSignal.knee,
      secondarySignal: PoseMetricSignal.horizonTilt,
      visibilityHint: 'Đặt camera thấy rõ Hông - Gối - Cổ chân',
      targetThreshold: 95.0,
      resetThreshold: 160.0,
      attemptThreshold: 140.0,
      requiredTargetFrames: 2,
      peakStatus: 'Độ sâu tốt',
      shallowFaultKey: 'squat_shallow',
      shallowMessage: 'Chưa đủ sâu — hạ hông thêm (< 95°)',
      shallowVoicePhrase: 'Hạ hông thấp hơn!',
      rules: <PoseFormRule>[
        PoseFormRule(
          checkType: PoseFormCheckType.minValue,
          signal: PoseMetricSignal.horizonTilt,
          min: 45.0,
          faultKey: 'squat_lean',
          message: 'Gập lưng quá sâu — giữ ngực mở',
          voicePhrase: 'Giữ ngực thẳng lên!',
          isSevere: true,
        ),
      ],
    ),
    PoseExerciseConfig(
      type: PoseExerciseType.lunges,
      group: PoseExerciseGroup.legs,
      cameraAngle: PoseCameraAngle.side90,
      engineKind: PoseEngineKind.rep,
      primarySignal: PoseMetricSignal.knee,
      secondarySignal: PoseMetricSignal.horizonTilt,
      visibilityHint: 'Đặt camera ngang thấy rõ Hông - Gối - Cổ chân',
      targetThreshold: 100.0,
      resetThreshold: 160.0,
      requiredTargetFrames: 2,
      rules: <PoseFormRule>[
        PoseFormRule(
          checkType: PoseFormCheckType.minValue,
          signal: PoseMetricSignal.horizonTilt,
          min: 65.0,
          faultKey: 'lunges_lean',
          message: 'Đổ lưng quá sâu (> 25°) — giữ thân thẳng',
          voicePhrase: 'Giữ lưng thẳng lên!',
          isSevere: true,
        ),
      ],
    ),
    PoseExerciseConfig(
      type: PoseExerciseType.bulgarianSplitSquat,
      group: PoseExerciseGroup.legs,
      cameraAngle: PoseCameraAngle.side90,
      engineKind: PoseEngineKind.rep,
      primarySignal: PoseMetricSignal.knee,
      secondarySignal: PoseMetricSignal.horizonTilt,
      visibilityHint: 'Đặt camera ngang thấy rõ chân trụ & trục lưng',
      targetThreshold: 95.0,
      resetThreshold: 160.0,
      requiredTargetFrames: 2,
      rules: <PoseFormRule>[
        PoseFormRule(
          checkType: PoseFormCheckType.minValue,
          signal: PoseMetricSignal.horizonTilt,
          min: 65.0,
          faultKey: 'bss_lean',
          message: 'Giữ trục lưng thẳng khi hạ gối',
          voicePhrase: 'Giữ ngực thẳng lên!',
          isSevere: true,
        ),
      ],
    ),
    PoseExerciseConfig(
      type: PoseExerciseType.sumoSquat,
      group: PoseExerciseGroup.legs,
      cameraAngle: PoseCameraAngle.front,
      engineKind: PoseEngineKind.rep,
      primarySignal: PoseMetricSignal.knee,
      secondarySignal: PoseMetricSignal.horizonTilt,
      visibilityHint: 'Đặt camera chính diện thấy rõ 2 cổ chân & vai',
      targetThreshold: 100.0,
      resetThreshold: 160.0,
      requiredTargetFrames: 2,
      rules: <PoseFormRule>[
        PoseFormRule(
          checkType: PoseFormCheckType.ankleDistanceRatioMin,
          min: 1.5,
          faultKey: 'sumo_squat_stance',
          message: 'Mở rộng hai chân hơn 1.5× độ rộng vai',
          voicePhrase: 'Mở rộng chân hơn!',
        ),
      ],
    ),
    PoseExerciseConfig(
      type: PoseExerciseType.jumpSquat,
      group: PoseExerciseGroup.legs,
      cameraAngle: PoseCameraAngle.side90,
      engineKind: PoseEngineKind.rep,
      primarySignal: PoseMetricSignal.knee,
      secondarySignal: PoseMetricSignal.ankleLift,
      visibilityHint: 'Đặt camera ngang thấy rõ toàn thân khi bật nhảy',
      targetThreshold: 100.0,
      resetThreshold: 165.0,
      requiredTargetFrames: 2,
      requireAnkleJumpLift: true,
      minAnkleJumpLiftRatio: 0.05,
      peakStatus: 'Sẵn sàng bật nhảy',
      jumpFaultKey: 'jump_squat_height',
      jumpMessage: 'Bật dứt khoát tách chân khỏi sàn',
      jumpVoicePhrase: 'Bật cao hơn nữa!',
    ),
    PoseExerciseConfig(
      type: PoseExerciseType.gluteBridge,
      group: PoseExerciseGroup.legs,
      cameraAngle: PoseCameraAngle.side90,
      engineKind: PoseEngineKind.rep,
      repDirection: RepDirection.extendThenReturn,
      primarySignal: PoseMetricSignal.hip,
      secondarySignal: PoseMetricSignal.knee,
      visibilityHint: 'Đặt camera ngang sát sàn thấy rõ Vai - Hông - Gối',
      targetThreshold: 165.0,
      resetThreshold: 125.0,
      attemptThreshold: 140.0,
      requiredTargetFrames: 2,
      peakStatus: 'Đẩy đỉnh hông tốt',
      shallowFaultKey: 'glute_bridge_low',
      shallowMessage: 'Đẩy hông cao hơn (> 165°)',
      shallowVoicePhrase: 'Đẩy hông cao lên!',
    ),
    PoseExerciseConfig(
      type: PoseExerciseType.wallSit,
      group: PoseExerciseGroup.legs,
      cameraAngle: PoseCameraAngle.side90,
      engineKind: PoseEngineKind.hold,
      primarySignal: PoseMetricSignal.knee,
      secondarySignal: PoseMetricSignal.hip,
      visibilityHint: 'Đặt camera ngang thấy rõ Hông - Gối - Cổ chân',
      holdGoodStatus: 'Giữ Wall Sit chuẩn',
      rules: <PoseFormRule>[
        PoseFormRule(
          checkType: PoseFormCheckType.minValue,
          signal: PoseMetricSignal.knee,
          min: 80.0,
          faultKey: 'wall_sit_too_low',
          message: 'Ngồi hơi thấp — nâng gối về 80°–105°',
          voicePhrase: 'Nâng hông cao chút!',
          requireVisibility: true,
        ),
        PoseFormRule(
          checkType: PoseFormCheckType.maxValue,
          signal: PoseMetricSignal.knee,
          max: 105.0,
          faultKey: 'wall_sit_too_high',
          message: 'Ngồi hơi cao — hạ gối về 80°–105°',
          voicePhrase: 'Hạ hông xuống chút!',
          requireVisibility: true,
        ),
        PoseFormRule(
          checkType: PoseFormCheckType.range,
          signal: PoseMetricSignal.hip,
          min: 80.0,
          max: 105.0,
          faultKey: 'wall_sit_hip',
          message: 'Giữ góc hông 80°–105° áp lưng tường',
          voicePhrase: 'Áp sát lưng tường!',
          requireVisibility: true,
        ),
      ],
    ),

    // ── NHÓM CƠ LÕI — CORE (7) ─────────────────────────────────────────────────
    PoseExerciseConfig(
      type: PoseExerciseType.plank,
      group: PoseExerciseGroup.core,
      cameraAngle: PoseCameraAngle.side90,
      engineKind: PoseEngineKind.hold,
      primarySignal: PoseMetricSignal.bodyLine,
      secondarySignal: PoseMetricSignal.horizonTilt,
      visibilityHint: 'Đưa toàn bộ cơ thể vào khung hình',
      verticalAbortTiltDeg: 45.0,
      verticalAbortHint: 'Vào tư thế Plank nằm ngang để bấm giờ',
      holdGoodStatus: 'Chuẩn form Plank',
      rules: <PoseFormRule>[
        PoseFormRule(
          checkType: PoseFormCheckType.minValue,
          signal: PoseMetricSignal.bodyLine,
          min: 155.0,
          faultKey: 'plank_hip',
          message: 'Võng/nhô hông — giữ thẳng lưng',
          voicePhrase: 'Siết bụng, giữ thẳng lưng!',
          isSevere: true,
          requireVisibility: true,
        ),
        PoseFormRule(
          checkType: PoseFormCheckType.maxValue,
          signal: PoseMetricSignal.horizonTilt,
          max: 28.0,
          faultKey: 'plank_hip',
          message: 'Võng/nhô hông — giữ thẳng lưng',
          voicePhrase: 'Siết bụng, giữ thẳng lưng!',
          isSevere: true,
        ),
      ],
    ),
    PoseExerciseConfig(
      type: PoseExerciseType.sidePlank,
      group: PoseExerciseGroup.core,
      cameraAngle: PoseCameraAngle.side90,
      engineKind: PoseEngineKind.hold,
      primarySignal: PoseMetricSignal.bodyLine,
      secondarySignal: PoseMetricSignal.elbow,
      visibilityHint: 'Đặt camera thấy rõ 1 khuỷu chống & thân thẳng',
      verticalAbortTiltDeg: 50.0,
      verticalAbortHint: 'Vào tư thế Plank nghiêng để bấm giờ',
      holdGoodStatus: 'Plank nghiêng chuẩn form',
      rules: <PoseFormRule>[
        PoseFormRule(
          checkType: PoseFormCheckType.minValue,
          signal: PoseMetricSignal.bodyLine,
          min: 165.0,
          faultKey: 'side_plank_hip',
          message: 'Giữ thân thẳng Vai–Hông–Cổ chân (> 165°)',
          voicePhrase: 'Nâng hông thẳng lên!',
          isSevere: true,
          requireVisibility: true,
        ),
        PoseFormRule(
          checkType: PoseFormCheckType.elbowUnderShoulder,
          max: 0.45,
          faultKey: 'side_plank_elbow',
          message: 'Đặt khuỷu tay thẳng dưới vai',
          voicePhrase: 'Chỉnh khuỷu dưới vai!',
        ),
      ],
    ),
    PoseExerciseConfig(
      type: PoseExerciseType.hollowBodyHold,
      group: PoseExerciseGroup.core,
      cameraAngle: PoseCameraAngle.side90,
      engineKind: PoseEngineKind.hold,
      primarySignal: PoseMetricSignal.hip,
      secondarySignal: PoseMetricSignal.knee,
      visibilityHint: 'Đặt camera ngang sát sàn thấy rõ lưng & chân',
      holdGoodStatus: 'Giữ Hollow Body chuẩn',
      rules: <PoseFormRule>[
        PoseFormRule(
          checkType: PoseFormCheckType.range,
          signal: PoseMetricSignal.hip,
          min: 140.0,
          max: 170.0,
          faultKey: 'hollow_hip',
          message: 'Cuộn xương chậu, góc hông 140°–170°',
          voicePhrase: 'Siết chặt cơ bụng!',
          requireVisibility: true,
        ),
        PoseFormRule(
          checkType: PoseFormCheckType.minValue,
          signal: PoseMetricSignal.knee,
          min: 160.0,
          faultKey: 'hollow_knee',
          message: 'Duỗi thẳng gối (> 160°)',
          voicePhrase: 'Thẳng gối ra!',
          requireVisibility: true,
        ),
        PoseFormRule(
          checkType: PoseFormCheckType.ankleAboveHip,
          faultKey: 'hollow_legs',
          message: 'Nhấc cổ chân cao hơn mặt hông',
          voicePhrase: 'Nâng nhẹ hai chân!',
          requireVisibility: true,
        ),
      ],
    ),
    PoseExerciseConfig(
      type: PoseExerciseType.supermanHold,
      group: PoseExerciseGroup.core,
      cameraAngle: PoseCameraAngle.side90,
      engineKind: PoseEngineKind.hold,
      primarySignal: PoseMetricSignal.hip,
      secondarySignal: PoseMetricSignal.bodyLine,
      visibilityHint: 'Đặt camera ngang thấy rõ vai, hông & cổ chân',
      holdGoodStatus: 'Giữ Superman chuẩn form',
      rules: <PoseFormRule>[
        PoseFormRule(
          checkType: PoseFormCheckType.shoulderAndAnkleAboveHip,
          faultKey: 'superman_lift',
          message: 'Nâng cả ngực và hai chân cao hơn hông',
          voicePhrase: 'Nâng tay chân lên!',
          requireVisibility: true,
        ),
        PoseFormRule(
          checkType: PoseFormCheckType.maxValue,
          signal: PoseMetricSignal.hip,
          max: 165.0,
          faultKey: 'superman_arch',
          message: 'Căng cơ lưng dưới giữ võng nhẹ (< 165°)',
          voicePhrase: 'Siết lưng nâng cao!',
          requireVisibility: true,
        ),
      ],
    ),
    PoseExerciseConfig(
      type: PoseExerciseType.sitUp,
      group: PoseExerciseGroup.core,
      cameraAngle: PoseCameraAngle.side90,
      engineKind: PoseEngineKind.rep,
      primarySignal: PoseMetricSignal.hip,
      secondarySignal: PoseMetricSignal.knee,
      visibilityHint: 'Đặt camera ngang thấy rõ Vai - Hông - Gối',
      targetThreshold: 80.0,
      resetThreshold: 135.0,
      requiredTargetFrames: 2,
      peakStatus: 'Siết bụng tốt',
    ),
    PoseExerciseConfig(
      type: PoseExerciseType.floorLegRaise,
      group: PoseExerciseGroup.core,
      cameraAngle: PoseCameraAngle.side90,
      engineKind: PoseEngineKind.rep,
      primarySignal: PoseMetricSignal.bodyLine,
      secondarySignal: PoseMetricSignal.knee,
      visibilityHint: 'Đặt camera ngang thấy rõ Vai - Hông - Cổ chân',
      targetThreshold: 105.0,
      resetThreshold: 160.0,
      requiredTargetFrames: 2,
      rules: <PoseFormRule>[
        PoseFormRule(
          checkType: PoseFormCheckType.minValue,
          signal: PoseMetricSignal.knee,
          min: 155.0,
          faultKey: 'floor_leg_raise_knee',
          message: 'Duỗi thẳng gối khi nâng chân (> 155°)',
          voicePhrase: 'Thẳng gối ra!',
        ),
      ],
    ),
    PoseExerciseConfig(
      type: PoseExerciseType.hangingLegRaise,
      group: PoseExerciseGroup.core,
      cameraAngle: PoseCameraAngle.side90,
      engineKind: PoseEngineKind.rep,
      primarySignal: PoseMetricSignal.hip,
      secondarySignal: PoseMetricSignal.horizonTilt,
      visibilityHint: 'Đặt camera ngang thấy rõ cổ tay trên xà & chân',
      targetThreshold: 95.0,
      resetThreshold: 155.0,
      requiredTargetFrames: 2,
      rules: <PoseFormRule>[
        PoseFormRule(
          checkType: PoseFormCheckType.wristAboveShoulder,
          faultKey: 'hlr_grip',
          message: 'Giữ hai tay treo chắc trên xà',
          voicePhrase: 'Bám chắc thanh xà!',
        ),
        PoseFormRule(
          checkType: PoseFormCheckType.minValue,
          signal: PoseMetricSignal.horizonTilt,
          min: 70.0,
          faultKey: 'hlr_swing',
          message: 'Đung đưa thân trên (> 20°) — hãm đà lại',
          voicePhrase: 'Đừng đung đưa người!',
          isSevere: true,
        ),
      ],
    ),

    // ── NHÓM CARDIO & TOÀN THÂN — CONDITIONING (4) ─────────────────────────────
    PoseExerciseConfig(
      type: PoseExerciseType.jumpingJacks,
      group: PoseExerciseGroup.conditioning,
      cameraAngle: PoseCameraAngle.front,
      engineKind: PoseEngineKind.rep,
      repDirection: RepDirection.extendThenReturn,
      primarySignal: PoseMetricSignal.shoulder,
      secondarySignal: PoseMetricSignal.knee,
      visibilityHint: 'Đặt camera chính diện thấy rõ toàn thân & hai tay',
      targetThreshold: 145.0,
      resetThreshold: 35.0,
      requiredTargetFrames: 2,
      requireAnkleSpreadOnPeak: true,
      minAnkleSpreadRatio: 1.25,
      peakStatus: 'Mở tay chân rộng',
      spreadFaultKey: 'jj_legs',
      spreadMessage: 'Bật mở rộng hai chân cùng lúc nâng tay',
      spreadVoicePhrase: 'Dang rộng chân hơn!',
    ),
    PoseExerciseConfig(
      type: PoseExerciseType.mountainClimbers,
      group: PoseExerciseGroup.conditioning,
      cameraAngle: PoseCameraAngle.side90,
      engineKind: PoseEngineKind.alternating,
      primarySignal: PoseMetricSignal.hip,
      secondarySignal: PoseMetricSignal.horizonTilt,
      visibilityHint: 'Đặt camera ngang thấy rõ tư thế Plank & 2 gối',
      targetThreshold: 95.0,
      resetThreshold: 130.0,
      requiredTargetFrames: 1,
      peakStatus: 'Nhịp co gối tốt',
      rules: <PoseFormRule>[
        PoseFormRule(
          checkType: PoseFormCheckType.maxValue,
          signal: PoseMetricSignal.horizonTilt,
          max: 35.0,
          faultKey: 'mc_hip_high',
          message: 'Hạ thấp mông, giữ lưng phẳng như Plank',
          voicePhrase: 'Hạ thấp hông xuống!',
          isSevere: true,
        ),
      ],
    ),
    PoseExerciseConfig(
      type: PoseExerciseType.highKnees,
      group: PoseExerciseGroup.conditioning,
      cameraAngle: PoseCameraAngle.side90,
      engineKind: PoseEngineKind.alternating,
      primarySignal: PoseMetricSignal.hip,
      secondarySignal: PoseMetricSignal.horizonTilt,
      visibilityHint: 'Đặt camera ngang thấy rõ Hông & hai đùi',
      targetThreshold: 100.0,
      resetThreshold: 135.0,
      requiredTargetFrames: 1,
      peakStatus: 'Nâng đùi tốt',
      rules: <PoseFormRule>[
        PoseFormRule(
          checkType: PoseFormCheckType.minValue,
          signal: PoseMetricSignal.horizonTilt,
          min: 65.0,
          faultKey: 'hk_lean',
          message: 'Giữ thân thẳng đứng khi nâng đùi',
          voicePhrase: 'Giữ thẳng lưng!',
        ),
      ],
    ),
    PoseExerciseConfig(
      type: PoseExerciseType.calfRaise,
      group: PoseExerciseGroup.conditioning,
      cameraAngle: PoseCameraAngle.side90,
      engineKind: PoseEngineKind.rep,
      repDirection: RepDirection.extendThenReturn,
      primarySignal: PoseMetricSignal.heelLift,
      secondarySignal: PoseMetricSignal.knee,
      visibilityHint: 'Đặt camera ngang thấp thấy rõ gót và mũi chân',
      targetThreshold: 0.08,
      resetThreshold: 0.025,
      requiredTargetFrames: 2,
      peakStatus: 'Nhón gót cao tốt',
      rules: <PoseFormRule>[
        PoseFormRule(
          checkType: PoseFormCheckType.minValue,
          signal: PoseMetricSignal.knee,
          min: 165.0,
          faultKey: 'calf_raise_knee',
          message: 'Giữ thẳng gối (> 165°) khi nhón gót',
          voicePhrase: 'Thẳng gối ra!',
        ),
      ],
    ),

    // ── NHÓM KỸ NĂNG — SKILL (1, MODEL TFLITE) ─────────────────────────────────
    PoseExerciseConfig(
      type: PoseExerciseType.frontLever,
      group: PoseExerciseGroup.skill,
      cameraAngle: PoseCameraAngle.side90,
      engineKind: PoseEngineKind.frontLeverModel,
      primarySignal: PoseMetricSignal.elbow,
      secondarySignal: PoseMetricSignal.bodyLine,
      visibilityHint: 'Đưa toàn bộ cơ thể vào khung hình',
      holdGoodStatus: 'Chuẩn form',
    ),
  ];

  static final Map<PoseExerciseType, PoseExerciseConfig> _byType =
      <PoseExerciseType, PoseExerciseConfig>{
        for (final cfg in allConfigs) cfg.type: cfg,
      };

  static final Map<String, String> _voicePhraseByFault = _buildVoiceMap();
  static final Set<String> _severeFaultKeys = _buildSevereFaultSet();

  static Map<String, String> _buildVoiceMap() {
    final map = <String, String>{
      'fl_bent_arms': 'Thẳng tay ra!',
      'fl_legs_low': 'Nâng chân lên!',
      'fl_legs_high': 'Hạ chân ngang vai!',
      'fl_hip_sag': 'Siết bụng, khóa hông!',
    };
    for (final cfg in allConfigs) {
      for (final rule in cfg.rules) {
        map.putIfAbsent(rule.faultKey, () => rule.voicePhrase);
      }
      if (cfg.shallowFaultKey != null && cfg.shallowVoicePhrase != null) {
        map.putIfAbsent(cfg.shallowFaultKey!, () => cfg.shallowVoicePhrase!);
      }
      if (cfg.fastDescentFaultKey != null &&
          cfg.fastDescentVoicePhrase != null) {
        map.putIfAbsent(
          cfg.fastDescentFaultKey!,
          () => cfg.fastDescentVoicePhrase!,
        );
      }
      if (cfg.jumpFaultKey != null && cfg.jumpVoicePhrase != null) {
        map.putIfAbsent(cfg.jumpFaultKey!, () => cfg.jumpVoicePhrase!);
      }
      if (cfg.spreadFaultKey != null && cfg.spreadVoicePhrase != null) {
        map.putIfAbsent(cfg.spreadFaultKey!, () => cfg.spreadVoicePhrase!);
      }
    }
    return Map<String, String>.unmodifiable(map);
  }

  static Set<String> _buildSevereFaultSet() {
    final set = <String>{'fl_bent_arms', 'fl_hip_sag'};
    for (final cfg in allConfigs) {
      for (final rule in cfg.rules) {
        if (rule.isSevere) set.add(rule.faultKey);
      }
    }
    return Set<String>.unmodifiable(set);
  }

  static PoseExerciseConfig configFor(PoseExerciseType type) {
    return _byType[type] ?? allConfigs.first;
  }

  static List<PoseExerciseConfig> configsForGroup(PoseExerciseGroup? group) {
    if (group == null) return allConfigs;
    return allConfigs.where((c) => c.group == group).toList(growable: false);
  }

  static int countForGroup(PoseExerciseGroup? group) {
    if (group == null) return allConfigs.length;
    return allConfigs.where((c) => c.group == group).length;
  }

  static String? voicePhraseForFault(String faultKey) {
    return _voicePhraseByFault[faultKey];
  }

  static bool isSevereFault(String? faultKey) {
    return faultKey != null && _severeFaultKeys.contains(faultKey);
  }
}
