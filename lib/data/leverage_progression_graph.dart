import '../models/calisthenics_models.dart';
import '../models/workout.dart';
import 'exercise_catalog_source.dart';

/// Siêu dữ liệu sinh cơ học & liên kết chuỗi tiến trình cho một động tác Calisthenics.
class LeverageNodeMeta {
  const LeverageNodeMeta({
    required this.exerciseId,
    required this.grade,
    required this.baseLdi,
    required this.pattern,
    this.isStraightArmOrHorizontalLever = false,
    this.homeFriendly = true,
    this.prerequisiteIds = const [],
    this.regressionId,
    this.progressionId,
    required this.biomechanicsCue,
    this.jointPrepCue = 'Khởi động kỹ khớp vai, cổ tay và kích hoạt cơ lõi trước khi vào hiệp chính.',
    this.targetStandard = '3×10 reps chuẩn',
    this.linkedSkillTreeId,
  });

  final String exerciseId;
  final LeverageGrade grade;
  final int baseLdi;
  final MovementPattern pattern;
  final bool isStraightArmOrHorizontalLever;
  final bool homeFriendly;
  final List<String> prerequisiteIds;
  final String? regressionId;
  final String? progressionId;
  final String biomechanicsCue;
  final String jointPrepCue;
  final String targetStandard;
  final String? linkedSkillTreeId;

  LeveragePillar get pillar => pattern.pillar;

  PersonalLeverageAssessment assessFor({
    double? heightCm,
    double? weightKg,
    double addedWeightKg = 0.0,
  }) {
    return LeverageBiomechanics.computePersonalLdi(
      baseLdi: baseLdi,
      pattern: pattern,
      isStraightArmOrHorizontalLever: isStraightArmOrHorizontalLever,
      heightCm: heightCm,
      weightKg: weightKg,
      addedWeightKg: addedWeightKg,
    );
  }
}

/// Một chuỗi tiến trình dọc có hệ thống (như `Push -> Planche`, `Pull -> Front Lever`).
class LeverageChainDefinition {
  const LeverageChainDefinition({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.pillar,
    required this.exerciseIds,
    this.linkedSkillTreeId,
  });

  final String id;
  final String title;
  final String subtitle;
  final LeveragePillar pillar;
  final List<String> exerciseIds;
  final String? linkedSkillTreeId;
}

/// Đồ thị sinh cơ học & liên kết tiến trình bao phủ 100% động tác trong `ExerciseCatalogSource`.
class LeverageProgressionGraph {
  LeverageProgressionGraph._();

  static const List<LeverageChainDefinition> chains = [
    LeverageChainDefinition(
      id: 'chain_horizontal_push_planche',
      title: 'Đẩy ngang → Planche',
      subtitle: 'Từ hít đất tường tại nhà tới đòn bẩy tay thẳng đỉnh cao (A → H+)',
      pillar: LeveragePillar.push,
      linkedSkillTreeId: 'planche',
      exerciseIds: [
        'wall_pushups',
        'incline_pushups',
        'knee_pushups',
        'pushups',
        'diamond_pushup',
        'decline_pushup',
        'archer_pushup',
        'scapular_pushup',
        'planche_lean_hold',
        'pseudo_planche_pushup',
        'frog_stand',
        'tuck_planche_hold',
        'adv_tuck_planche_hold',
        'one_leg_planche_hold',
        'straddle_planche',
        'half_lay_planche',
        'full_planche',
        'maltese_hold',
        'one_arm_planche_hold',
      ],
    ),
    LeverageChainDefinition(
      id: 'chain_vertical_push_hspu',
      title: 'Đẩy dọc → Handstand & 90° Push-Up',
      subtitle: 'Xây vai dọc an toàn bằng Pike, tường và chuyển sang trồng chuối tự do (A → E+)',
      pillar: LeveragePillar.push,
      linkedSkillTreeId: 'hspu_90deg',
      exerciseIds: [
        'bench_dip',
        'pike_pushups',
        'crow_pose_hold',
        'elevated_pike_pushup',
        'deep_dip',
        'wall_handstand_hold',
        'wall_hspu_negative',
        'wall_hspu',
        'freestanding_handstand',
        'deficit_hspu',
        'freestanding_hspu',
        'ninety_degree_hold',
        'ninety_degree_pushup',
      ],
    ),
    LeverageChainDefinition(
      id: 'chain_pull_muscleup_oap',
      title: 'Kéo ngang & Dọc → Muscle-Up · Kéo xà 1 tay',
      subtitle: 'Từ khung cửa/khăn tại nhà đến kéo xà bùng nổ & kéo xà một tay (A → E)',
      pillar: LeveragePillar.pull,
      linkedSkillTreeId: 'one_arm_pullup_tree',
      exerciseIds: [
        'dead_hang',
        'doorframe_row',
        'active_scapular_hang',
        'australian_pullup',
        'elevated_inverted_row',
        'negative_pullup',
        'chin_up',
        'strict_pullup',
        'archer_row',
        'wide_pullup',
        'chest_to_bar_pullup',
        'lsit_pullup',
        'archer_pullup',
        'typewriter_pullup',
        'bar_muscle_up',
        'assisted_oap',
        'one_arm_pullup',
      ],
    ),
    LeverageChainDefinition(
      id: 'chain_levers_front_back',
      title: 'Đòn bẩy kéo & mở vai → Back / Front Lever',
      subtitle: 'Gia cố gân tay thẳng từ German Hang tới Full Front Lever & SAT (A → F)',
      pillar: LeveragePillar.pull,
      linkedSkillTreeId: 'front_lever',
      exerciseIds: [
        'skin_the_cat',
        'german_hang',
        'tuck_back_lever',
        'adv_tuck_back_lever',
        'straddle_back_lever',
        'full_back_lever',
        'tuck_front_lever',
        'tuck_front_lever_row',
        'adv_tuck_front_lever',
        'one_leg_front_lever',
        'front_lever_raise',
        'straddle_front_lever',
        'half_lay_front_lever',
        'full_front_lever',
        'front_lever_pullup',
        'front_lever_touch',
        'sat_hold',
      ],
    ),
    LeverageChainDefinition(
      id: 'chain_core_compression_manna',
      title: 'Lực nén & Trục lõi → L-Sit · Dragon Flag · Manna',
      subtitle: 'Kết hợp sức mạnh cơ gập hông và chống duỗi cột sống (A → H)',
      pillar: LeveragePillar.core,
      linkedSkillTreeId: 'compression_manna',
      exerciseIds: [
        'dead_bug',
        'plank',
        'hollow_body_hold',
        'seated_pike_compression',
        'hanging_leg_raise',
        'tuck_lsit',
        'one_leg_lsit',
        'lsit_hold',
        'tuck_dragon_flag',
        'dragon_flag_negative',
        'straddle_dragon_flag',
        'dragon_flag',
        'human_flag_hold',
        'vsit_hold',
        'manna_hold',
      ],
    ),
    LeverageChainDefinition(
      id: 'chain_legs_unilateral_nordic',
      title: 'Chân đơn & Gân kheo tại nhà → Pistol · Nordic · Dragon',
      subtitle: 'Xây dựng sức mạnh từng chân, bảo vệ gối và gân kheo không cần tạ (A → D+)',
      pillar: LeveragePillar.legs,
      linkedSkillTreeId: 'unilateral_legs',
      exerciseIds: [
        'glute_bridge',
        'squat',
        'cossack_squat',
        'lunges',
        'bulgarian_split_squat',
        'reverse_nordic_curl',
        'assisted_pistol_squat',
        'nordic_hamstring_negative',
        'pistol_squat',
        'sissy_squat',
        'shrimp_squat',
        'nordic_hamstring_curl',
        'dragon_squat',
      ],
    ),
  ];

  static const Map<String, LeverageNodeMeta> _curated = {
    // ── Joint Prep & Mobility ──
    'wrist_mobility_flow': LeverageNodeMeta(
      exerciseId: 'wrist_mobility_flow',
      grade: LeverageGrade.a,
      baseLdi: 6,
      pattern: MovementPattern.ringsAndMixed,
      biomechanicsCue: 'Làm ấm bao khớp và gân gấp cổ tay trước mọi bài chống tay thẳng.',
      jointPrepCue: 'Giữ lực ép vừa phải 3/10, không bật nhún mạnh ở góc gập sâu.',
      targetStandard: '60–90 giây đầu mỗi buổi đẩy',
    ),
    'scapular_pushup': LeverageNodeMeta(
      exerciseId: 'scapular_pushup',
      grade: LeverageGrade.a,
      baseLdi: 10,
      pattern: MovementPattern.horizontalPush,
      isStraightArmOrHorizontalLever: true,
      prerequisiteIds: ['wrist_mobility_flow'],
      progressionId: 'planche_lean_hold',
      biomechanicsCue: 'Tạo lực đẩy gù bả vai (protraction) nền tảng cho mọi biến thể Planche.',
      targetStandard: '3×15 reps khóa thẳng khuỷu',
      linkedSkillTreeId: 'planche',
    ),
    'dead_hang': LeverageNodeMeta(
      exerciseId: 'dead_hang',
      grade: LeverageGrade.a,
      baseLdi: 9,
      pattern: MovementPattern.verticalPull,
      progressionId: 'active_scapular_hang',
      biomechanicsCue: 'Tăng sức bền cầm nắm cẳng tay và giải nén khớp vai trước buổi kéo.',
      targetStandard: '3×45 giây bám chắc xà',
    ),
    'active_scapular_hang': LeverageNodeMeta(
      exerciseId: 'active_scapular_hang',
      grade: LeverageGrade.a,
      baseLdi: 12,
      pattern: MovementPattern.verticalPull,
      prerequisiteIds: ['dead_hang'],
      regressionId: 'dead_hang',
      progressionId: 'negative_pullup',
      biomechanicsCue: 'Khởi động pha ghìm bả vai (depression) để cơ xô gánh tải thay vì khớp vai.',
      targetStandard: '3×12 reps giữ đỉnh 2 giây',
      linkedSkillTreeId: 'one_arm_pullup_tree',
    ),
    'german_hang': LeverageNodeMeta(
      exerciseId: 'german_hang',
      grade: LeverageGrade.b,
      baseLdi: 22,
      pattern: MovementPattern.horizontalPull,
      isStraightArmOrHorizontalLever: true,
      homeFriendly: false,
      prerequisiteIds: ['skin_the_cat'],
      regressionId: 'skin_the_cat',
      progressionId: 'tuck_back_lever',
      biomechanicsCue: 'Kéo giãn chủ động bao khớp vai trước và gân nhị đầu dưới tải trọng cơ thể.',
      jointPrepCue: 'Tuyệt đối không thả rơi người qua đầu; luôn có điểm đỡ chân khi mới tập.',
      targetStandard: '3×25 giây kiểm soát êm',
      linkedSkillTreeId: 'back_lever',
    ),
    'active_pike_stretch': LeverageNodeMeta(
      exerciseId: 'active_pike_stretch',
      grade: LeverageGrade.a,
      baseLdi: 8,
      pattern: MovementPattern.coreCompression,
      progressionId: 'seated_pike_compression',
      biomechanicsCue: 'Mở biên độ gân kheo giúp giảm lực kháng đối khi nâng chân trong L-Sit và V-Sit.',
      targetStandard: '3×40 giây lưng thẳng',
      linkedSkillTreeId: 'compression_manna',
    ),
    'thoracic_bridge_prep': LeverageNodeMeta(
      exerciseId: 'thoracic_bridge_prep',
      grade: LeverageGrade.a,
      baseLdi: 10,
      pattern: MovementPattern.verticalPush,
      progressionId: 'wall_handstand_hold',
      biomechanicsCue: 'Mở cột sống ngực để cánh tay duỗi thẳng hoàn toàn trên đầu khi Handstand.',
      targetStandard: '2×8 nhịp mỗi bên',
    ),

    // ── Horizontal Push & Planche Chain ──
    'wall_pushups': LeverageNodeMeta(
      exerciseId: 'wall_pushups',
      grade: LeverageGrade.a,
      baseLdi: 7,
      pattern: MovementPattern.horizontalPush,
      progressionId: 'incline_pushups',
      biomechanicsCue: 'Góc thân dựng gần đứng nên chỉ chịu ~25–30% trọng lượng cơ thể.',
      targetStandard: '3×15 reps chậm',
    ),
    'incline_pushups': LeverageNodeMeta(
      exerciseId: 'incline_pushups',
      grade: LeverageGrade.a,
      baseLdi: 11,
      pattern: MovementPattern.horizontalPush,
      regressionId: 'wall_pushups',
      progressionId: 'knee_pushups',
      biomechanicsCue: 'Giảm dần chiều cao điểm tựa tay để tăng tỷ lệ trọng lượng dồn lên ngực vai.',
      targetStandard: '3×12 reps chuẩn',
    ),
    'knee_pushups': LeverageNodeMeta(
      exerciseId: 'knee_pushups',
      grade: LeverageGrade.a,
      baseLdi: 13,
      pattern: MovementPattern.horizontalPush,
      regressionId: 'incline_pushups',
      progressionId: 'pushups',
      biomechanicsCue: 'Rút ngắn cánh tay đòn tại đầu gối (~50% tải trọng cơ thể).',
      targetStandard: '3×15 reps thân thẳng',
    ),
    'pushups': LeverageNodeMeta(
      exerciseId: 'pushups',
      grade: LeverageGrade.aPlus,
      baseLdi: 16,
      pattern: MovementPattern.horizontalPush,
      prerequisiteIds: ['scapular_pushup'],
      regressionId: 'knee_pushups',
      progressionId: 'diamond_pushup',
      biomechanicsCue: 'Đòn bẩy chuẩn (~64% trọng lượng cơ thể) kiểm soát trục vai – hông – gót chân.',
      targetStandard: '3×15 reps ngực chạm gần sàn',
    ),
    'diamond_pushup': LeverageNodeMeta(
      exerciseId: 'diamond_pushup',
      grade: LeverageGrade.b,
      baseLdi: 21,
      pattern: MovementPattern.horizontalPush,
      prerequisiteIds: ['pushups'],
      regressionId: 'pushups',
      progressionId: 'decline_pushup',
      biomechanicsCue: 'Khép tay làm tăng cánh tay đòn tại khớp khuỷu và tải trọng tay sau.',
      targetStandard: '3×12 reps sạch',
    ),
    'decline_pushup': LeverageNodeMeta(
      exerciseId: 'decline_pushup',
      grade: LeverageGrade.b,
      baseLdi: 23,
      pattern: MovementPattern.horizontalPush,
      prerequisiteIds: ['pushups'],
      regressionId: 'diamond_pushup',
      progressionId: 'archer_pushup',
      biomechanicsCue: 'Kê cao chân dồn thêm trọng tâm về phía vai trước và ngực trên (~75% tải trọng).',
      targetStandard: '3×12 reps không võng lưng',
    ),
    'archer_pushup': LeverageNodeMeta(
      exerciseId: 'archer_pushup',
      grade: LeverageGrade.bPlus,
      baseLdi: 30,
      pattern: MovementPattern.horizontalPush,
      prerequisiteIds: ['decline_pushup'],
      regressionId: 'decline_pushup',
      progressionId: 'pseudo_planche_pushup',
      biomechanicsCue: 'Dịch trọng tâm lệch 1 bên giúp tăng gần gấp đôi tải trên tay đẩy chính.',
      targetStandard: '3×8 reps mỗi bên',
    ),
    'planche_lean_hold': LeverageNodeMeta(
      exerciseId: 'planche_lean_hold',
      grade: LeverageGrade.b,
      baseLdi: 24,
      pattern: MovementPattern.horizontalPush,
      isStraightArmOrHorizontalLever: true,
      prerequisiteIds: ['wrist_mobility_flow', 'scapular_pushup', 'pushups'],
      regressionId: 'scapular_pushup',
      progressionId: 'pseudo_planche_pushup',
      biomechanicsCue: 'Mỗi cm chồm vai vượt quá cổ tay làm tăng theo hàm mũ mô-men xoắn lên cơ vai trước.',
      jointPrepCue: 'Xoay ngón tay chéo 45° ra ngoài để giảm áp lực lên cổ tay.',
      targetStandard: '4×25 giây vai vượt cổ tay',
      linkedSkillTreeId: 'planche',
    ),
    'pseudo_planche_pushup': LeverageNodeMeta(
      exerciseId: 'pseudo_planche_pushup',
      grade: LeverageGrade.c,
      baseLdi: 36,
      pattern: MovementPattern.horizontalPush,
      isStraightArmOrHorizontalLever: true,
      prerequisiteIds: ['planche_lean_hold', 'archer_pushup'],
      regressionId: 'planche_lean_hold',
      progressionId: 'tuck_planche_hold',
      biomechanicsCue: 'Mô phỏng trực tiếp góc lực Planche động, rất nhạy với chiều cao và tỷ lệ vai/hông.',
      targetStandard: '3×10 reps giữ độ chồm suốt hiệp',
      linkedSkillTreeId: 'planche',
    ),
    'frog_stand': LeverageNodeMeta(
      exerciseId: 'frog_stand',
      grade: LeverageGrade.b,
      baseLdi: 22,
      pattern: MovementPattern.horizontalPush,
      isStraightArmOrHorizontalLever: true,
      prerequisiteIds: ['wrist_mobility_flow', 'pushups'],
      regressionId: 'planche_lean_hold',
      progressionId: 'tuck_planche_hold',
      biomechanicsCue: 'Dùng điểm tì đầu gối lên tay sau để làm quen cảm giác cân bằng trọng tâm phía trước.',
      targetStandard: '3×30 giây cân bằng êm',
      linkedSkillTreeId: 'planche',
    ),
    'tuck_planche': LeverageNodeMeta(
      exerciseId: 'tuck_planche',
      grade: LeverageGrade.c,
      baseLdi: 42,
      pattern: MovementPattern.horizontalPush,
      isStraightArmOrHorizontalLever: true,
      prerequisiteIds: ['frog_stand', 'planche_lean_hold'],
      regressionId: 'frog_stand',
      progressionId: 'adv_tuck_planche_hold',
      biomechanicsCue: 'Khóa thẳng khuỷu tay, thu sát gối để rút ngắn cánh tay đòn từ vai tới khối tâm.',
      targetStandard: '4×15 giây khóa khuỷu',
      linkedSkillTreeId: 'planche',
    ),
    'tuck_planche_hold': LeverageNodeMeta(
      exerciseId: 'tuck_planche_hold',
      grade: LeverageGrade.c,
      baseLdi: 42,
      pattern: MovementPattern.horizontalPush,
      isStraightArmOrHorizontalLever: true,
      prerequisiteIds: ['frog_stand', 'planche_lean_hold', 'pseudo_planche_pushup'],
      regressionId: 'frog_stand',
      progressionId: 'adv_tuck_planche_hold',
      biomechanicsCue: 'Thu gọn đùi sát ngực giúp tâm khối lượng nằm gần nhất với trục vai khi tay thẳng.',
      targetStandard: '4×15 giây lưng ngang sàn',
      linkedSkillTreeId: 'planche',
    ),
    'tuck_planche_pushup': LeverageNodeMeta(
      exerciseId: 'tuck_planche_pushup',
      grade: LeverageGrade.d,
      baseLdi: 58,
      pattern: MovementPattern.horizontalPush,
      isStraightArmOrHorizontalLever: true,
      prerequisiteIds: ['tuck_planche_hold', 'pseudo_planche_pushup'],
      regressionId: 'pseudo_planche_pushup',
      progressionId: 'adv_tuck_planche_hold',
      biomechanicsCue: 'Cầu nối sức mạnh đẩy uốn tay với đòn bẩy chồm vai cho Straddle Planche.',
      targetStandard: '3×6 reps sạch',
      linkedSkillTreeId: 'planche',
    ),
    'adv_tuck_planche_hold': LeverageNodeMeta(
      exerciseId: 'adv_tuck_planche_hold',
      grade: LeverageGrade.cPlus,
      baseLdi: 52,
      pattern: MovementPattern.horizontalPush,
      isStraightArmOrHorizontalLever: true,
      prerequisiteIds: ['tuck_planche_hold'],
      regressionId: 'tuck_planche_hold',
      progressionId: 'one_leg_planche_hold',
      biomechanicsCue: 'Mở hông phẳng lưng đẩy tâm khối lượng lùi xa vai, buộc phải chồm vai sâu hơn.',
      targetStandard: '4×12 giây lưng phẳng',
      linkedSkillTreeId: 'planche',
    ),
    'one_leg_planche_hold': LeverageNodeMeta(
      exerciseId: 'one_leg_planche_hold',
      grade: LeverageGrade.d,
      baseLdi: 64,
      pattern: MovementPattern.horizontalPush,
      isStraightArmOrHorizontalLever: true,
      prerequisiteIds: ['adv_tuck_planche_hold'],
      regressionId: 'adv_tuck_planche_hold',
      progressionId: 'straddle_planche',
      biomechanicsCue: 'Duỗi một chân tăng dần mô-men xoắn vai đồng thời rèn cơ mông chống xoay lệch.',
      targetStandard: '4×10 giây mỗi bên',
      linkedSkillTreeId: 'planche',
    ),
    'straddle_planche': LeverageNodeMeta(
      exerciseId: 'straddle_planche',
      grade: LeverageGrade.e,
      baseLdi: 82,
      pattern: MovementPattern.horizontalPush,
      isStraightArmOrHorizontalLever: true,
      prerequisiteIds: ['one_leg_planche_hold', 'tuck_planche_pushup'],
      regressionId: 'one_leg_planche_hold',
      progressionId: 'half_lay_planche',
      biomechanicsCue: 'Tách rộng hai chân rút ngắn cánh tay đòn hiệu dụng ~18% so với Full Planche.',
      targetStandard: '4×8 giây không võng hông',
      linkedSkillTreeId: 'planche',
    ),
    'half_lay_planche': LeverageNodeMeta(
      exerciseId: 'half_lay_planche',
      grade: LeverageGrade.ePlus,
      baseLdi: 91,
      pattern: MovementPattern.horizontalPush,
      isStraightArmOrHorizontalLever: true,
      prerequisiteIds: ['straddle_planche'],
      regressionId: 'straddle_planche',
      progressionId: 'full_planche',
      biomechanicsCue: 'Đùi khép thẳng cùng trục thân, chỉ thu gọn cẳng chân tạo bước đệm cuối trước Full.',
      targetStandard: '4×6 giây phẳng trục',
      linkedSkillTreeId: 'planche',
    ),
    'full_planche': LeverageNodeMeta(
      exerciseId: 'full_planche',
      grade: LeverageGrade.f,
      baseLdi: 100,
      pattern: MovementPattern.horizontalPush,
      isStraightArmOrHorizontalLever: true,
      prerequisiteIds: ['half_lay_planche', 'straddle_planche'],
      regressionId: 'half_lay_planche',
      progressionId: 'maltese_hold',
      biomechanicsCue: 'Mốc chuẩn tham chiếu LDI = 100: toàn bộ trọng tâm treo ngang xa nhất tính từ khớp vai.',
      jointPrepCue: 'Chỉ tập khi gân nhị đầu và cổ tay đã thích nghi vững từ các bậc Straddle/Half-Lay.',
      targetStandard: '3×5–8 giây thẳng tắp',
      linkedSkillTreeId: 'planche',
    ),
    'planche_airplane_hold': LeverageNodeMeta(
      exerciseId: 'planche_airplane_hold',
      grade: LeverageGrade.fPlus,
      baseLdi: 118,
      pattern: MovementPattern.ringsAndMixed,
      isStraightArmOrHorizontalLever: true,
      homeFriendly: false,
      prerequisiteIds: ['full_planche'],
      regressionId: 'full_planche',
      progressionId: 'maltese_hold',
      biomechanicsCue: 'Mở rộng góc tay sang ngang làm tăng đột biến lực cắt lên khớp vai và gân tay trước.',
      targetStandard: '3×5 giây khóa vai',
      linkedSkillTreeId: 'planche',
    ),
    'maltese_hold': LeverageNodeMeta(
      exerciseId: 'maltese_hold',
      grade: LeverageGrade.g,
      baseLdi: 142,
      pattern: MovementPattern.ringsAndMixed,
      isStraightArmOrHorizontalLever: true,
      homeFriendly: false,
      prerequisiteIds: ['full_planche', 'rto_support_hold'],
      regressionId: 'full_planche',
      progressionId: 'one_arm_planche_hold',
      biomechanicsCue: 'Độ mở tay rộng sát hông đòi hỏi mô-men vai và gân nhị đầu cực đại (~1.4× Full Planche).',
      targetStandard: '3×4–5 giây chuẩn',
      linkedSkillTreeId: 'planche',
    ),
    'one_arm_planche_hold': LeverageNodeMeta(
      exerciseId: 'one_arm_planche_hold',
      grade: LeverageGrade.hPlus,
      baseLdi: 210,
      pattern: MovementPattern.horizontalPush,
      isStraightArmOrHorizontalLever: true,
      prerequisiteIds: ['full_planche'],
      regressionId: 'maltese_hold',
      biomechanicsCue: 'Toàn bộ khối lượng và mô-men ngang dồn lên duy nhất một cổ tay và khớp vai.',
      targetStandard: '3×3–4 giây kiểm soát',
      linkedSkillTreeId: 'planche',
    ),
    'ring_support_hold': LeverageNodeMeta(
      exerciseId: 'ring_support_hold',
      grade: LeverageGrade.b,
      baseLdi: 23,
      pattern: MovementPattern.ringsAndMixed,
      isStraightArmOrHorizontalLever: true,
      homeFriendly: false,
      prerequisiteIds: ['parallel_bar_dip'],
      regressionId: 'parallel_bar_dip',
      progressionId: 'rto_support_hold',
      biomechanicsCue: 'Môi trường vòng treo không ổn định kích hoạt mạnh các cơ ổn định quanh khớp vai.',
      targetStandard: '3×30 giây vững không rung',
      linkedSkillTreeId: 'rings_elite',
    ),
    'rto_support_hold': LeverageNodeMeta(
      exerciseId: 'rto_support_hold',
      grade: LeverageGrade.c,
      baseLdi: 42,
      pattern: MovementPattern.ringsAndMixed,
      isStraightArmOrHorizontalLever: true,
      homeFriendly: false,
      prerequisiteIds: ['ring_support_hold'],
      regressionId: 'ring_support_hold',
      progressionId: 'ring_dip',
      biomechanicsCue: 'Xoay ngửa vòng 45° kéo căng có kiểm soát gân nhị đầu để chuẩn bị cho Iron Cross/Planche.',
      targetStandard: '3×25 giây xoay 45°',
      linkedSkillTreeId: 'rings_elite',
    ),
    'ring_pushup': LeverageNodeMeta(
      exerciseId: 'ring_pushup',
      grade: LeverageGrade.bPlus,
      baseLdi: 28,
      pattern: MovementPattern.ringsAndMixed,
      homeFriendly: false,
      prerequisiteIds: ['pushups', 'ring_support_hold'],
      regressionId: 'pushups',
      progressionId: 'ring_dip',
      biomechanicsCue: 'Tăng biên độ khép ngực sâu và ép ổn định xương bả vai trên dây treo tự do.',
      targetStandard: '3×12 reps RTO ở đỉnh',
    ),
    'ring_dip': LeverageNodeMeta(
      exerciseId: 'ring_dip',
      grade: LeverageGrade.c,
      baseLdi: 39,
      pattern: MovementPattern.ringsAndMixed,
      homeFriendly: false,
      prerequisiteIds: ['deep_dip', 'rto_support_hold'],
      regressionId: 'deep_dip',
      progressionId: 'iron_cross_hold',
      biomechanicsCue: 'Đòi hỏi kiểm soát cả sức mạnh đẩy dọc lẫn ổn định khép tay trên mặt phẳng không cố định.',
      targetStandard: '3×8 reps xoay vòng đỉnh',
      linkedSkillTreeId: 'rings_elite',
    ),
    'iron_cross_hold': LeverageNodeMeta(
      exerciseId: 'iron_cross_hold',
      grade: LeverageGrade.fPlus,
      baseLdi: 122,
      pattern: MovementPattern.ringsAndMixed,
      isStraightArmOrHorizontalLever: true,
      homeFriendly: false,
      prerequisiteIds: ['rto_support_hold', 'ring_dip'],
      regressionId: 'rto_support_hold',
      progressionId: 'victorian_hold',
      biomechanicsCue: 'Cánh tay dang ngang 90° khiến lực nén vai và mô-men gân khuỷu tay đạt ngưỡng chuyên sâu.',
      jointPrepCue: 'Tiến cấp cực chậm theo tháng; tuyệt đối dừng ngay nếu nhói mặt trong khuỷu tay.',
      targetStandard: '3×5 giây ngang vai',
      linkedSkillTreeId: 'rings_elite',
    ),
    'victorian_hold': LeverageNodeMeta(
      exerciseId: 'victorian_hold',
      grade: LeverageGrade.g,
      baseLdi: 165,
      pattern: MovementPattern.ringsAndMixed,
      isStraightArmOrHorizontalLever: true,
      homeFriendly: false,
      prerequisiteIds: ['iron_cross_hold', 'full_front_lever'],
      regressionId: 'iron_cross_hold',
      biomechanicsCue: 'Kết hợp đòn bẩy ngang của Front Lever với lực ấn tay ngược trên vòng treo.',
      targetStandard: '3×4 giây ngang vòng',
      linkedSkillTreeId: 'rings_elite',
    ),

    // ── Vertical Push & HSPU Chain ──
    'bench_dip': LeverageNodeMeta(
      exerciseId: 'bench_dip',
      grade: LeverageGrade.a,
      baseLdi: 14,
      pattern: MovementPattern.verticalPush,
      progressionId: 'parallel_bar_dip',
      biomechanicsCue: 'Trọng lượng chia sẻ giữa chân và tay, phù hợp xây nền tảng tay sau tại nhà.',
      targetStandard: '3×15 reps kiểm soát',
    ),
    'parallel_bar_dip': LeverageNodeMeta(
      exerciseId: 'parallel_bar_dip',
      grade: LeverageGrade.b,
      baseLdi: 24,
      pattern: MovementPattern.verticalPush,
      prerequisiteIds: ['pushups', 'bench_dip'],
      regressionId: 'bench_dip',
      progressionId: 'deep_dip',
      biomechanicsCue: 'Nâng trọn trọng lượng cơ thể theo phương dọc; rất nhạy với cân nặng và tạ đeo thêm.',
      targetStandard: '3×12 reps sạch',
    ),
    'deep_dip': LeverageNodeMeta(
      exerciseId: 'deep_dip',
      grade: LeverageGrade.bPlus,
      baseLdi: 30,
      pattern: MovementPattern.verticalPush,
      prerequisiteIds: ['parallel_bar_dip'],
      regressionId: 'parallel_bar_dip',
      progressionId: 'ring_dip',
      biomechanicsCue: 'Tăng biên độ gập vai sâu giúp chuẩn bị lực đẩy chuyển pha cho Muscle-Up và 90° Push-Up.',
      targetStandard: '3×10 reps sâu kiểm soát',
    ),
    'pike_pushups': LeverageNodeMeta(
      exerciseId: 'pike_pushups',
      grade: LeverageGrade.aPlus,
      baseLdi: 18,
      pattern: MovementPattern.verticalPush,
      prerequisiteIds: ['pushups', 'wrist_mobility_flow'],
      regressionId: 'decline_pushup',
      progressionId: 'elevated_pike_pushup',
      biomechanicsCue: 'Dựng hông chữ V chuyển hướng lực đẩy từ ngực sang vai trước theo phương đứng.',
      targetStandard: '3×12 reps đầu tiến về trước tay',
      linkedSkillTreeId: 'hspu_90deg',
    ),
    'crow_pose_hold': LeverageNodeMeta(
      exerciseId: 'crow_pose_hold',
      grade: LeverageGrade.aPlus,
      baseLdi: 17,
      pattern: MovementPattern.verticalPush,
      prerequisiteIds: ['wrist_mobility_flow'],
      progressionId: 'wall_handstand_hold',
      biomechanicsCue: 'Luyện phản xạ bấu ngón tay để hãm ngã trước khi đảo ngược người trồng chuối.',
      targetStandard: '3×30 giây êm',
      linkedSkillTreeId: 'handstand',
    ),
    'elevated_pike_pushup': LeverageNodeMeta(
      exerciseId: 'elevated_pike_pushup',
      grade: LeverageGrade.b,
      baseLdi: 25,
      pattern: MovementPattern.verticalPush,
      prerequisiteIds: ['pike_pushups'],
      regressionId: 'pike_pushups',
      progressionId: 'wall_hspu_negative',
      biomechanicsCue: 'Thân trên dựng gần vuông góc sàn, mô phỏng ~70% tải trọng đẩy của HSPU thực.',
      targetStandard: '3×10 reps trên ghế vững',
      linkedSkillTreeId: 'hspu_90deg',
    ),
    'wall_handstand_hold': LeverageNodeMeta(
      exerciseId: 'wall_handstand_hold',
      grade: LeverageGrade.b,
      baseLdi: 23,
      pattern: MovementPattern.verticalPush,
      prerequisiteIds: ['crow_pose_hold', 'thoracic_bridge_prep'],
      regressionId: 'elevated_pike_pushup',
      progressionId: 'freestanding_handstand',
      biomechanicsCue: 'Ngực hướng tường khóa thẳng trục cổ tay – vai – hông – gót chân.',
      targetStandard: '3×45 giây không ưỡn lưng',
      linkedSkillTreeId: 'handstand',
    ),
    'wall_hspu_negative': LeverageNodeMeta(
      exerciseId: 'wall_hspu_negative',
      grade: LeverageGrade.bPlus,
      baseLdi: 32,
      pattern: MovementPattern.verticalPush,
      prerequisiteIds: ['elevated_pike_pushup', 'wall_handstand_hold'],
      regressionId: 'elevated_pike_pushup',
      progressionId: 'wall_hspu',
      biomechanicsCue: 'Pha hạ chậm phát triển lực hãm vai và tay sau khi nâng toàn bộ trọng lượng cơ thể.',
      targetStandard: '4×5 reps hạ chậm 4 giây',
      linkedSkillTreeId: 'hspu_90deg',
    ),
    'wall_hspu': LeverageNodeMeta(
      exerciseId: 'wall_hspu',
      grade: LeverageGrade.c,
      baseLdi: 42,
      pattern: MovementPattern.verticalPush,
      prerequisiteIds: ['wall_hspu_negative'],
      regressionId: 'wall_hspu_negative',
      progressionId: 'deficit_hspu',
      biomechanicsCue: 'Đẩy trọn 100% khối lượng cơ thể theo trục thẳng đứng với sự hỗ trợ thăng bằng từ tường.',
      targetStandard: '3×6–8 reps sạch',
      linkedSkillTreeId: 'hspu_90deg',
    ),
    'freestanding_handstand': LeverageNodeMeta(
      exerciseId: 'freestanding_handstand',
      grade: LeverageGrade.c,
      baseLdi: 39,
      pattern: MovementPattern.verticalPush,
      prerequisiteIds: ['wall_handstand_hold'],
      regressionId: 'wall_handstand_hold',
      progressionId: 'freestanding_hspu',
      biomechanicsCue: 'Điều chỉnh trọng tâm liên tục bằng khớp cổ tay và lực siết mông-bụng thẳng trục.',
      targetStandard: '3×30 giây tự do',
      linkedSkillTreeId: 'handstand',
    ),
    'handstand_pushup': LeverageNodeMeta(
      exerciseId: 'handstand_pushup',
      grade: LeverageGrade.d,
      baseLdi: 58,
      pattern: MovementPattern.verticalPush,
      prerequisiteIds: ['wall_hspu', 'freestanding_handstand'],
      regressionId: 'wall_hspu',
      progressionId: 'ninety_degree_hold',
      biomechanicsCue: 'Đòi hỏi đồng thời sức mạnh đẩy vai dọc tối đa và kiểm soát thăng bằng cổ tay.',
      targetStandard: '3×5 reps không chạm tường',
      linkedSkillTreeId: 'hspu_90deg',
    ),
    'deficit_hspu': LeverageNodeMeta(
      exerciseId: 'deficit_hspu',
      grade: LeverageGrade.cPlus,
      baseLdi: 54,
      pattern: MovementPattern.verticalPush,
      prerequisiteIds: ['wall_hspu'],
      regressionId: 'wall_hspu',
      progressionId: 'freestanding_hspu',
      biomechanicsCue: 'Tăng biên độ vai dưới ngang tay giúp phá điểm yếu đáy cho 90° Push-Up.',
      targetStandard: '3×5 reps chạm vai sát bục',
      linkedSkillTreeId: 'hspu_90deg',
    ),
    'freestanding_hspu': LeverageNodeMeta(
      exerciseId: 'freestanding_hspu',
      grade: LeverageGrade.d,
      baseLdi: 62,
      pattern: MovementPattern.verticalPush,
      prerequisiteIds: ['deficit_hspu', 'freestanding_handstand'],
      regressionId: 'deficit_hspu',
      progressionId: 'ninety_degree_hold',
      biomechanicsCue: 'Chuyển trọng tâm chồm nhẹ về trước trong pha hạ để duy trì thăng bằng trục đứng.',
      targetStandard: '3×4 reps tự do',
      linkedSkillTreeId: 'hspu_90deg',
    ),
    'ninety_degree_hold': LeverageNodeMeta(
      exerciseId: 'ninety_degree_hold',
      grade: LeverageGrade.dPlus,
      baseLdi: 72,
      pattern: MovementPattern.horizontalPush,
      isStraightArmOrHorizontalLever: true,
      prerequisiteIds: ['freestanding_hspu', 'pseudo_planche_pushup'],
      regressionId: 'freestanding_hspu',
      progressionId: 'ninety_degree_pushup',
      biomechanicsCue: 'Trạng thái khóa ngang gập tay kết hợp giữa mô-men Planche và lực giữ vai HSPU.',
      targetStandard: '3×8 giây giữ ngang',
      linkedSkillTreeId: 'hspu_90deg',
    ),
    'ninety_degree_pushup': LeverageNodeMeta(
      exerciseId: 'ninety_degree_pushup',
      grade: LeverageGrade.e,
      baseLdi: 85,
      pattern: MovementPattern.horizontalPush,
      isStraightArmOrHorizontalLever: true,
      prerequisiteIds: ['ninety_degree_hold'],
      regressionId: 'ninety_degree_hold',
      biomechanicsCue: 'Phối hợp đẩy xoay vai liên tục từ phương ngang sang phương thẳng đứng.',
      targetStandard: '3×3 reps liền mạch',
      linkedSkillTreeId: 'hspu_90deg',
    ),

    // ── Horizontal/Vertical Pull, Muscle-Up & OAP Chain ──
    'doorframe_row': LeverageNodeMeta(
      exerciseId: 'doorframe_row',
      grade: LeverageGrade.a,
      baseLdi: 10,
      pattern: MovementPattern.horizontalPull,
      progressionId: 'australian_pullup',
      biomechanicsCue: 'Tạo nền tảng kéo lưng tại nhà hoàn toàn không cần xà đơn.',
      targetStandard: '3×15 reps ép chặt bả vai',
    ),
    'australian_pullup': LeverageNodeMeta(
      exerciseId: 'australian_pullup',
      grade: LeverageGrade.a,
      baseLdi: 14,
      pattern: MovementPattern.horizontalPull,
      regressionId: 'doorframe_row',
      progressionId: 'elevated_inverted_row',
      biomechanicsCue: 'Đòn bẩy nghiêng ~55–65% trọng lượng cơ thể giúp tăng sức kéo lưng giữa & xô.',
      targetStandard: '3×14 reps ngực chạm xà',
    ),
    'elevated_inverted_row': LeverageNodeMeta(
      exerciseId: 'elevated_inverted_row',
      grade: LeverageGrade.aPlus,
      baseLdi: 19,
      pattern: MovementPattern.horizontalPull,
      prerequisiteIds: ['australian_pullup'],
      regressionId: 'australian_pullup',
      progressionId: 'archer_row',
      biomechanicsCue: 'Thân nằm ngang song song sàn tăng lực cản kéo ngang lên ~72% trọng lượng.',
      targetStandard: '3×12 reps sạch',
    ),
    'archer_row': LeverageNodeMeta(
      exerciseId: 'archer_row',
      grade: LeverageGrade.bPlus,
      baseLdi: 29,
      pattern: MovementPattern.horizontalPull,
      prerequisiteIds: ['elevated_inverted_row'],
      regressionId: 'elevated_inverted_row',
      progressionId: 'archer_pullup',
      biomechanicsCue: 'Phân tải kéo lệch một bên rèn sức mạnh xô đơn bên và kiểm soát xoay cột sống.',
      targetStandard: '3×8 reps mỗi bên',
    ),
    'negative_pullup': LeverageNodeMeta(
      exerciseId: 'negative_pullup',
      grade: LeverageGrade.aPlus,
      baseLdi: 18,
      pattern: MovementPattern.verticalPull,
      prerequisiteIds: ['active_scapular_hang', 'australian_pullup'],
      regressionId: 'active_scapular_hang',
      progressionId: 'chin_up',
      biomechanicsCue: 'Pha hạ lệch tâm khỏe hơn ~25% pha kéo lên, là cầu nối nhanh nhất tới cái kéo xà đầu tiên.',
      targetStandard: '4×5 reps hạ đều 5 giây',
      linkedSkillTreeId: 'one_arm_pullup_tree',
    ),
    'chin_up': LeverageNodeMeta(
      exerciseId: 'chin_up',
      grade: LeverageGrade.b,
      baseLdi: 22,
      pattern: MovementPattern.verticalPull,
      prerequisiteIds: ['negative_pullup'],
      regressionId: 'negative_pullup',
      progressionId: 'strict_pullup',
      biomechanicsCue: 'Cầm ngửa tay huy động thêm cơ nhị đầu giúp kéo trọn trọng lượng cơ thể hiệu quả.',
      targetStandard: '3×10 reps duỗi thẳng đáy',
    ),
    'strict_pullup': LeverageNodeMeta(
      exerciseId: 'strict_pullup',
      grade: LeverageGrade.b,
      baseLdi: 24,
      pattern: MovementPattern.verticalPull,
      prerequisiteIds: ['active_scapular_hang', 'negative_pullup'],
      regressionId: 'chin_up',
      progressionId: 'chest_to_bar_pullup',
      biomechanicsCue: 'Chuẩn kéo dọc cơ bản; tải trọng tăng trực tiếp theo cân nặng và tạ đeo thêm.',
      targetStandard: '3×10 reps cằm qua xà',
      linkedSkillTreeId: 'one_arm_pullup_tree',
    ),
    'wide_pullup': LeverageNodeMeta(
      exerciseId: 'wide_pullup',
      grade: LeverageGrade.bPlus,
      baseLdi: 28,
      pattern: MovementPattern.verticalPull,
      prerequisiteIds: ['strict_pullup'],
      regressionId: 'strict_pullup',
      progressionId: 'archer_pullup',
      biomechanicsCue: 'Mở rộng tay cầm giảm đòn bẩy tay trước và cô lập tối đa cơ xô ngoài.',
      targetStandard: '3×8 reps kiểm soát',
    ),
    'chest_to_bar_pullup': LeverageNodeMeta(
      exerciseId: 'chest_to_bar_pullup',
      grade: LeverageGrade.c,
      baseLdi: 36,
      pattern: MovementPattern.verticalPull,
      prerequisiteIds: ['strict_pullup'],
      regressionId: 'strict_pullup',
      progressionId: 'bar_muscle_up',
      biomechanicsCue: 'Phát lực tốc độ kéo thanh xà xuống ngang ngực để mở cửa cho pha chuyển tiếp Muscle-Up.',
      targetStandard: '3×6 reps ngực chạm xà',
      linkedSkillTreeId: 'muscle_up',
    ),
    'lsit_pullup': LeverageNodeMeta(
      exerciseId: 'lsit_pullup',
      grade: LeverageGrade.c,
      baseLdi: 38,
      pattern: MovementPattern.verticalPull,
      prerequisiteIds: ['strict_pullup', 'lsit_hold'],
      regressionId: 'strict_pullup',
      progressionId: 'typewriter_pullup',
      biomechanicsCue: 'Giữ hai chân song song sàn khóa cứng trục bụng, loại bỏ hoàn toàn đà đung đưa.',
      targetStandard: '3×6 reps sạch',
      linkedSkillTreeId: 'one_arm_pullup_tree',
    ),
    'archer_pullup': LeverageNodeMeta(
      exerciseId: 'archer_pullup',
      grade: LeverageGrade.cPlus,
      baseLdi: 48,
      pattern: MovementPattern.verticalPull,
      prerequisiteIds: ['wide_pullup', 'archer_row'],
      regressionId: 'wide_pullup',
      progressionId: 'typewriter_pullup',
      biomechanicsCue: 'Dồn ~75% lực kéo vào 1 bên xô và cánh tay, bước đệm trực tiếp tới OAP.',
      targetStandard: '3×5 reps mỗi bên',
      linkedSkillTreeId: 'one_arm_pullup_tree',
    ),
    'typewriter_pullup': LeverageNodeMeta(
      exerciseId: 'typewriter_pullup',
      grade: LeverageGrade.cPlus,
      baseLdi: 50,
      pattern: MovementPattern.verticalPull,
      prerequisiteIds: ['archer_pullup'],
      regressionId: 'archer_pullup',
      progressionId: 'assisted_oap',
      biomechanicsCue: 'Tăng thời gian chịu tải đẳng trường ở góc kéo khó nhất gần đỉnh xà.',
      targetStandard: '3×6 lượt trượt ngang',
      linkedSkillTreeId: 'one_arm_pullup_tree',
    ),
    'bar_muscle_up': LeverageNodeMeta(
      exerciseId: 'bar_muscle_up',
      grade: LeverageGrade.c,
      baseLdi: 44,
      pattern: MovementPattern.verticalPull,
      prerequisiteIds: ['chest_to_bar_pullup', 'straight_bar_dip'],
      regressionId: 'chest_to_bar_pullup',
      progressionId: 'assisted_oap',
      biomechanicsCue: 'Kết hợp gia tốc kéo xô vòng chữ C quanh xà và pha chuyển tiếp đẩy tay sau.',
      targetStandard: '3×3 reps sạch không gãy gối',
      linkedSkillTreeId: 'muscle_up',
    ),
    'assisted_oap': LeverageNodeMeta(
      exerciseId: 'assisted_oap',
      grade: LeverageGrade.d,
      baseLdi: 63,
      pattern: MovementPattern.verticalPull,
      prerequisiteIds: ['archer_pullup', 'typewriter_pullup'],
      regressionId: 'typewriter_pullup',
      progressionId: 'one_arm_pullup',
      biomechanicsCue: 'Giảm dần độ cao tay phụ nắm khăn để chuyển từ kéo lệch sang kéo đơn tay thật.',
      targetStandard: '4×4 reps mỗi bên',
      linkedSkillTreeId: 'one_arm_pullup_tree',
    ),
    'one_arm_pullup': LeverageNodeMeta(
      exerciseId: 'one_arm_pullup',
      grade: LeverageGrade.e,
      baseLdi: 86,
      pattern: MovementPattern.verticalPull,
      prerequisiteIds: ['assisted_oap'],
      regressionId: 'assisted_oap',
      biomechanicsCue: 'Một cánh tay và cơ xô gánh toàn bộ khối lượng cơ thể cùng mô-men chống xoay.',
      jointPrepCue: 'Giữ tối thiểu 48–72 giờ hồi phục giữa các buổi OAP để bảo vệ gân khuỷu tay.',
      targetStandard: '3×2 reps mỗi tay',
      linkedSkillTreeId: 'one_arm_pullup_tree',
    ),

    // ── Front Lever & Back Lever Chain ──
    'skin_the_cat': LeverageNodeMeta(
      exerciseId: 'skin_the_cat',
      grade: LeverageGrade.b,
      baseLdi: 20,
      pattern: MovementPattern.horizontalPull,
      isStraightArmOrHorizontalLever: true,
      homeFriendly: false,
      prerequisiteIds: ['active_scapular_hang'],
      progressionId: 'german_hang',
      biomechanicsCue: 'Xây dựng biên độ xoay vai và khả năng kiểm soát tay thẳng trước Front/Back Lever.',
      targetStandard: '3×5 vòng êm',
      linkedSkillTreeId: 'back_lever',
    ),
    'tuck_back_lever': LeverageNodeMeta(
      exerciseId: 'tuck_back_lever',
      grade: LeverageGrade.bPlus,
      baseLdi: 29,
      pattern: MovementPattern.horizontalPull,
      isStraightArmOrHorizontalLever: true,
      homeFriendly: false,
      prerequisiteIds: ['german_hang'],
      regressionId: 'german_hang',
      progressionId: 'adv_tuck_back_lever',
      biomechanicsCue: 'Đòn bẩy ngắn giúp vai trước và gân nhị đầu làm quen tải đẳng trường tay thẳng.',
      targetStandard: '4×20 giây thẳng khuỷu',
      linkedSkillTreeId: 'back_lever',
    ),
    'adv_tuck_back_lever': LeverageNodeMeta(
      exerciseId: 'adv_tuck_back_lever',
      grade: LeverageGrade.c,
      baseLdi: 38,
      pattern: MovementPattern.horizontalPull,
      isStraightArmOrHorizontalLever: true,
      homeFriendly: false,
      prerequisiteIds: ['tuck_back_lever'],
      regressionId: 'tuck_back_lever',
      progressionId: 'straddle_back_lever',
      biomechanicsCue: 'Mở phẳng lưng kéo dài cánh tay đòn từ vai tới hông.',
      targetStandard: '4×15 giây ngang sàn',
      linkedSkillTreeId: 'back_lever',
    ),
    'straddle_back_lever': LeverageNodeMeta(
      exerciseId: 'straddle_back_lever',
      grade: LeverageGrade.cPlus,
      baseLdi: 48,
      pattern: MovementPattern.horizontalPull,
      isStraightArmOrHorizontalLever: true,
      homeFriendly: false,
      prerequisiteIds: ['adv_tuck_back_lever'],
      regressionId: 'adv_tuck_back_lever',
      progressionId: 'full_back_lever',
      biomechanicsCue: 'Tách rộng hai chân giảm khoảng cách trọng tâm so với Full Back Lever.',
      targetStandard: '4×12 giây chắc trục',
      linkedSkillTreeId: 'back_lever',
    ),
    'full_back_lever': LeverageNodeMeta(
      exerciseId: 'full_back_lever',
      grade: LeverageGrade.d,
      baseLdi: 59,
      pattern: MovementPattern.horizontalPull,
      isStraightArmOrHorizontalLever: true,
      homeFriendly: false,
      prerequisiteIds: ['straddle_back_lever'],
      regressionId: 'straddle_back_lever',
      progressionId: 'tuck_front_lever',
      biomechanicsCue: 'Giữ thân nằm úp thẳng hàng song song sàn; nhạy mạnh với chiều cao người tập.',
      targetStandard: '4×10 giây chuẩn form',
      linkedSkillTreeId: 'back_lever',
    ),
    'tuck_front_lever': LeverageNodeMeta(
      exerciseId: 'tuck_front_lever',
      grade: LeverageGrade.bPlus,
      baseLdi: 32,
      pattern: MovementPattern.horizontalPull,
      isStraightArmOrHorizontalLever: true,
      prerequisiteIds: ['strict_pullup', 'hollow_body_hold'],
      regressionId: 'active_scapular_hang',
      progressionId: 'adv_tuck_front_lever',
      biomechanicsCue: 'Khóa thẳng khuỷu và ấn thanh xà về phía hông bằng cơ xô khi gối thu sát ngực.',
      targetStandard: '4×18 giây ngang vai',
      linkedSkillTreeId: 'front_lever',
    ),
    'tuck_front_lever_row': LeverageNodeMeta(
      exerciseId: 'tuck_front_lever_row',
      grade: LeverageGrade.cPlus,
      baseLdi: 47,
      pattern: MovementPattern.horizontalPull,
      isStraightArmOrHorizontalLever: true,
      prerequisiteIds: ['tuck_front_lever', 'elevated_inverted_row'],
      regressionId: 'elevated_inverted_row',
      progressionId: 'adv_tuck_front_lever',
      biomechanicsCue: 'Tăng sức kéo cơ lưng giữa và xô trực tiếp theo góc nằm ngang của Front Lever.',
      targetStandard: '3×6 reps chạm hông',
      linkedSkillTreeId: 'front_lever',
    ),
    'adv_tuck_front_lever': LeverageNodeMeta(
      exerciseId: 'adv_tuck_front_lever',
      grade: LeverageGrade.c,
      baseLdi: 44,
      pattern: MovementPattern.horizontalPull,
      isStraightArmOrHorizontalLever: true,
      prerequisiteIds: ['tuck_front_lever'],
      regressionId: 'tuck_front_lever',
      progressionId: 'one_leg_front_lever',
      biomechanicsCue: 'Duỗi mở góc đùi phẳng lưng làm tăng rõ rệt mô-men lực lên cơ xô và cơ lõi.',
      targetStandard: '4×15 giây thẳng khuỷu',
      linkedSkillTreeId: 'front_lever',
    ),
    'one_leg_front_lever': LeverageNodeMeta(
      exerciseId: 'one_leg_front_lever',
      grade: LeverageGrade.d,
      baseLdi: 58,
      pattern: MovementPattern.horizontalPull,
      isStraightArmOrHorizontalLever: true,
      prerequisiteIds: ['adv_tuck_front_lever'],
      regressionId: 'adv_tuck_front_lever',
      progressionId: 'straddle_front_lever',
      biomechanicsCue: 'Tăng dần cánh tay đòn bất đối xứng, rèn ổn định chống xoay thắt lưng.',
      targetStandard: '4×12 giây mỗi bên',
      linkedSkillTreeId: 'front_lever',
    ),
    'front_lever_raise': LeverageNodeMeta(
      exerciseId: 'front_lever_raise',
      grade: LeverageGrade.d,
      baseLdi: 60,
      pattern: MovementPattern.horizontalPull,
      isStraightArmOrHorizontalLever: true,
      prerequisiteIds: ['adv_tuck_front_lever'],
      regressionId: 'tuck_front_lever',
      progressionId: 'straddle_front_lever',
      biomechanicsCue: 'Rèn sức mạnh kéo vai thẳng tay qua toàn bộ cung mô-men cực đại nằm ngang.',
      targetStandard: '3×6 reps chậm',
      linkedSkillTreeId: 'front_lever',
    ),
    'straddle_front_lever': LeverageNodeMeta(
      exerciseId: 'straddle_front_lever',
      grade: LeverageGrade.dPlus,
      baseLdi: 70,
      pattern: MovementPattern.horizontalPull,
      isStraightArmOrHorizontalLever: true,
      prerequisiteIds: ['one_leg_front_lever', 'front_lever_raise'],
      regressionId: 'one_leg_front_lever',
      progressionId: 'half_lay_front_lever',
      biomechanicsCue: 'Tách chân rộng thu gọn tâm khối lượng về gần vai hơn ~16% so với Full.',
      targetStandard: '4×10 giây phẳng người',
      linkedSkillTreeId: 'front_lever',
    ),
    'half_lay_front_lever': LeverageNodeMeta(
      exerciseId: 'half_lay_front_lever',
      grade: LeverageGrade.e,
      baseLdi: 79,
      pattern: MovementPattern.horizontalPull,
      isStraightArmOrHorizontalLever: true,
      prerequisiteIds: ['straddle_front_lever'],
      regressionId: 'straddle_front_lever',
      progressionId: 'full_front_lever',
      biomechanicsCue: 'Giữ hông và đùi thẳng ngang, chỉ gập cẳng chân làm bước đệm sát nhất tới Full.',
      targetStandard: '4×8 giây chuẩn form',
      linkedSkillTreeId: 'front_lever',
    ),
    'full_front_lever': LeverageNodeMeta(
      exerciseId: 'full_front_lever',
      grade: LeverageGrade.e,
      baseLdi: 84,
      pattern: MovementPattern.horizontalPull,
      isStraightArmOrHorizontalLever: true,
      prerequisiteIds: ['half_lay_front_lever', 'straddle_front_lever'],
      regressionId: 'half_lay_front_lever',
      progressionId: 'front_lever_pullup',
      biomechanicsCue: 'Toàn thân khóa thẳng nằm ngửa song song sàn; chiều cao ảnh hưởng lớn tới mô-men xô.',
      targetStandard: '3×8–12 giây thẳng trục',
      linkedSkillTreeId: 'front_lever',
    ),
    'front_lever_pullup': LeverageNodeMeta(
      exerciseId: 'front_lever_pullup',
      grade: LeverageGrade.ePlus,
      baseLdi: 95,
      pattern: MovementPattern.horizontalPull,
      isStraightArmOrHorizontalLever: true,
      prerequisiteIds: ['full_front_lever', 'tuck_front_lever_row'],
      regressionId: 'full_front_lever',
      progressionId: 'front_lever_touch',
      biomechanicsCue: 'Kết hợp giữ đòn bẩy ngang tối đa và lực kéo uốn tay toàn biên độ.',
      targetStandard: '3×3–4 reps chuẩn',
      linkedSkillTreeId: 'front_lever',
    ),
    'front_lever_touch': LeverageNodeMeta(
      exerciseId: 'front_lever_touch',
      grade: LeverageGrade.f,
      baseLdi: 108,
      pattern: MovementPattern.horizontalPull,
      isStraightArmOrHorizontalLever: true,
      prerequisiteIds: ['front_lever_pullup'],
      regressionId: 'front_lever_pullup',
      progressionId: 'sat_hold',
      biomechanicsCue: 'Đòi hỏi sức kéo cuối biên độ cực cao để ép sát thân vào thanh xà ngang.',
      targetStandard: '3×4 giây chạm xà',
      linkedSkillTreeId: 'front_lever',
    ),
    'sat_hold': LeverageNodeMeta(
      exerciseId: 'sat_hold',
      grade: LeverageGrade.fPlus,
      baseLdi: 120,
      pattern: MovementPattern.horizontalPull,
      isStraightArmOrHorizontalLever: true,
      prerequisiteIds: ['front_lever_touch'],
      regressionId: 'front_lever_touch',
      biomechanicsCue: 'Biến thể tay ngửa đặt tải cực lớn lên cơ nhị đầu và xô dưới ở tư thế ngang xà.',
      targetStandard: '3×4–5 giây giữ chắc',
      linkedSkillTreeId: 'front_lever',
    ),

    // ── Core, Compression & Lateral Flag Chain ──
    'dead_bug': LeverageNodeMeta(
      exerciseId: 'dead_bug',
      grade: LeverageGrade.a,
      baseLdi: 10,
      pattern: MovementPattern.coreCompression,
      progressionId: 'plank',
      biomechanicsCue: 'Học phản xạ cuộn xương chậu sau (PPT) dán lưng dưới để bảo vệ cột sống.',
      targetStandard: '3×12 reps mỗi bên',
      linkedSkillTreeId: 'dragon_flag_core',
    ),
    'plank': LeverageNodeMeta(
      exerciseId: 'plank',
      grade: LeverageGrade.a,
      baseLdi: 12,
      pattern: MovementPattern.coreCompression,
      regressionId: 'dead_bug',
      progressionId: 'hollow_body_hold',
      biomechanicsCue: 'Đòn bẩy chống duỗi cơ bản giữ trục thẳng vai – hông – cổ chân.',
      targetStandard: '3×45 giây không võng lưng',
      linkedSkillTreeId: 'dragon_flag_core',
    ),
    'hollow_body_hold': LeverageNodeMeta(
      exerciseId: 'hollow_body_hold',
      grade: LeverageGrade.aPlus,
      baseLdi: 17,
      pattern: MovementPattern.coreCompression,
      isStraightArmOrHorizontalLever: true,
      prerequisiteIds: ['dead_bug', 'plank'],
      regressionId: 'plank',
      progressionId: 'tuck_dragon_flag',
      biomechanicsCue: 'Nền tảng khóa cứng đường lực cho Handstand, Planche, Front Lever và Dragon Flag.',
      targetStandard: '3×40 giây lưng dưới dán sàn',
      linkedSkillTreeId: 'dragon_flag_core',
    ),
    'seated_pike_compression': LeverageNodeMeta(
      exerciseId: 'seated_pike_compression',
      grade: LeverageGrade.aPlus,
      baseLdi: 18,
      pattern: MovementPattern.coreCompression,
      prerequisiteIds: ['active_pike_stretch'],
      regressionId: 'active_pike_stretch',
      progressionId: 'tuck_lsit',
      biomechanicsCue: 'Kích hoạt sức mạnh nén cơ gập hông và đùi trước ở biên độ ngắn nhất.',
      targetStandard: '3×12 reps không ngả lưng',
      linkedSkillTreeId: 'compression_manna',
    ),
    'hanging_leg_raise': LeverageNodeMeta(
      exerciseId: 'hanging_leg_raise',
      grade: LeverageGrade.b,
      baseLdi: 23,
      pattern: MovementPattern.coreCompression,
      isStraightArmOrHorizontalLever: true,
      prerequisiteIds: ['hollow_body_hold', 'dead_hang'],
      regressionId: 'leg_raises',
      progressionId: 'lsit_hold',
      biomechanicsCue: 'Cuộn xương chậu nâng chân chạm xà giúp đồng bộ bụng dưới và lực nén hông.',
      targetStandard: '3×10 reps không vung đà',
      linkedSkillTreeId: 'compression_manna',
    ),
    'tuck_lsit': LeverageNodeMeta(
      exerciseId: 'tuck_lsit',
      grade: LeverageGrade.aPlus,
      baseLdi: 19,
      pattern: MovementPattern.coreCompression,
      prerequisiteIds: ['seated_pike_compression'],
      regressionId: 'seated_pike_compression',
      progressionId: 'one_leg_lsit',
      biomechanicsCue: 'Ghìm mạnh bả vai xuống sàn để nhấc thân với cánh tay đòn chân ngắn nhất.',
      targetStandard: '3×20 giây vai xa tai',
      linkedSkillTreeId: 'compression_manna',
    ),
    'one_leg_lsit': LeverageNodeMeta(
      exerciseId: 'one_leg_lsit',
      grade: LeverageGrade.b,
      baseLdi: 24,
      pattern: MovementPattern.coreCompression,
      isStraightArmOrHorizontalLever: true,
      prerequisiteIds: ['tuck_lsit'],
      regressionId: 'tuck_lsit',
      progressionId: 'lsit_hold',
      biomechanicsCue: 'Duỗi thẳng từng chân một để tăng dần tải lên cơ gập hông và cơ bụng dưới.',
      targetStandard: '3×15 giây mỗi chân',
      linkedSkillTreeId: 'compression_manna',
    ),
    'lsit_hold': LeverageNodeMeta(
      exerciseId: 'lsit_hold',
      grade: LeverageGrade.b,
      baseLdi: 26,
      pattern: MovementPattern.coreCompression,
      isStraightArmOrHorizontalLever: true,
      prerequisiteIds: ['one_leg_lsit', 'hanging_leg_raise'],
      regressionId: 'one_leg_lsit',
      progressionId: 'vsit_hold',
      biomechanicsCue: 'Khóa thẳng hai gối tạo góc 90° chuẩn; người có chân dài chịu mô-men nén lớn hơn.',
      targetStandard: '3×20 giây thẳng gối',
      linkedSkillTreeId: 'compression_manna',
    ),
    'vsit_hold': LeverageNodeMeta(
      exerciseId: 'vsit_hold',
      grade: LeverageGrade.dPlus,
      baseLdi: 72,
      pattern: MovementPattern.coreCompression,
      isStraightArmOrHorizontalLever: true,
      prerequisiteIds: ['lsit_hold', 'active_pike_stretch'],
      regressionId: 'lsit_hold',
      progressionId: 'manna_hold',
      biomechanicsCue: 'Đẩy hông về trước và nén sâu góc bụng-đùi < 50° bằng cả vai sau và gập hông.',
      targetStandard: '3×12 giây nâng cao chân',
      linkedSkillTreeId: 'compression_manna',
    ),
    'manna_hold': LeverageNodeMeta(
      exerciseId: 'manna_hold',
      grade: LeverageGrade.h,
      baseLdi: 175,
      pattern: MovementPattern.coreCompression,
      isStraightArmOrHorizontalLever: true,
      prerequisiteIds: ['vsit_hold'],
      regressionId: 'vsit_hold',
      biomechanicsCue: 'Mốc đỉnh cao về độ mở vai sau và lực nén hông tuyệt đối trong Calisthenics.',
      targetStandard: '3×5 giây thân ngang vai',
      linkedSkillTreeId: 'compression_manna',
    ),
    'tuck_dragon_flag': LeverageNodeMeta(
      exerciseId: 'tuck_dragon_flag',
      grade: LeverageGrade.b,
      baseLdi: 25,
      pattern: MovementPattern.coreCompression,
      isStraightArmOrHorizontalLever: true,
      prerequisiteIds: ['hollow_body_hold'],
      regressionId: 'hollow_body_hold',
      progressionId: 'dragon_flag_negative',
      biomechanicsCue: 'Thu gọn gối giúp hạ chậm trục lưng dưới trên bả vai an toàn hơn nhiều so với duỗi thẳng.',
      targetStandard: '3×8 reps kiểm soát',
      linkedSkillTreeId: 'dragon_flag_core',
    ),
    'dragon_flag_negative': LeverageNodeMeta(
      exerciseId: 'dragon_flag_negative',
      grade: LeverageGrade.bPlus,
      baseLdi: 33,
      pattern: MovementPattern.coreCompression,
      isStraightArmOrHorizontalLever: true,
      prerequisiteIds: ['tuck_dragon_flag'],
      regressionId: 'tuck_dragon_flag',
      progressionId: 'straddle_dragon_flag',
      biomechanicsCue: 'Pha hạ thẳng thân tạo sức căng cực lớn trên toàn bộ thành bụng trước và cơ xô.',
      targetStandard: '3×5 reps hạ 4 giây',
      linkedSkillTreeId: 'dragon_flag_core',
    ),
    'straddle_dragon_flag': LeverageNodeMeta(
      exerciseId: 'straddle_dragon_flag',
      grade: LeverageGrade.c,
      baseLdi: 39,
      pattern: MovementPattern.coreCompression,
      isStraightArmOrHorizontalLever: true,
      prerequisiteIds: ['dragon_flag_negative'],
      regressionId: 'dragon_flag_negative',
      progressionId: 'dragon_flag',
      biomechanicsCue: 'Tách chân rút ngắn cánh tay đòn trước khi chuyển sang Dragon Flag khép chân hoàn chỉnh.',
      targetStandard: '3×6 reps thẳng hông',
      linkedSkillTreeId: 'dragon_flag_core',
    ),
    'dragon_flag': LeverageNodeMeta(
      exerciseId: 'dragon_flag',
      grade: LeverageGrade.c,
      baseLdi: 44,
      pattern: MovementPattern.coreCompression,
      isStraightArmOrHorizontalLever: true,
      prerequisiteIds: ['straddle_dragon_flag'],
      regressionId: 'straddle_dragon_flag',
      progressionId: 'human_flag_hold',
      biomechanicsCue: 'Toàn bộ trọng lượng thân dưới tạo mô-men chống duỗi dài nhất từ điểm tựa bả vai.',
      targetStandard: '3×5 reps sạch không gãy hông',
      linkedSkillTreeId: 'dragon_flag_core',
    ),
    'human_flag_hold': LeverageNodeMeta(
      exerciseId: 'human_flag_hold',
      grade: LeverageGrade.cPlus,
      baseLdi: 53,
      pattern: MovementPattern.coreCompression,
      isStraightArmOrHorizontalLever: true,
      homeFriendly: false,
      prerequisiteIds: ['dragon_flag', 'windshield_wiper'],
      regressionId: 'dragon_flag',
      biomechanicsCue: 'Lực kéo tay trên + lực đẩy tay dưới khóa chặt cơ liên sườn chống gập ngang.',
      targetStandard: '3×8 giây mỗi bên',
      linkedSkillTreeId: 'human_flag',
    ),

    // ── Lower Body (Unilateral & Posterior Chain) ──
    'glute_bridge': LeverageNodeMeta(
      exerciseId: 'glute_bridge',
      grade: LeverageGrade.a,
      baseLdi: 8,
      pattern: MovementPattern.lowerBody,
      progressionId: 'single_leg_glute_bridge',
      biomechanicsCue: 'Kích hoạt cơ mông và gân kheo an toàn trước các bài chuỗi sau nặng.',
      targetStandard: '3×15 reps giữ đỉnh 2 giây',
    ),
    'squat': LeverageNodeMeta(
      exerciseId: 'squat',
      grade: LeverageGrade.a,
      baseLdi: 12,
      pattern: MovementPattern.lowerBody,
      progressionId: 'cossack_squat',
      biomechanicsCue: 'Phát triển nền tảng gập gối – hông đối xứng hai chân không cần dụng cụ.',
      targetStandard: '3×20 reps sâu chuẩn form',
      linkedSkillTreeId: 'unilateral_legs',
    ),
    'cossack_squat': LeverageNodeMeta(
      exerciseId: 'cossack_squat',
      grade: LeverageGrade.aPlus,
      baseLdi: 17,
      pattern: MovementPattern.lowerBody,
      prerequisiteIds: ['squat'],
      regressionId: 'squat',
      progressionId: 'assisted_pistol_squat',
      biomechanicsCue: 'Mở linh hoạt khớp háng và cổ chân cần thiết cho đáy sâu của Pistol & Dragon Squat.',
      targetStandard: '3×10 reps mỗi bên',
      linkedSkillTreeId: 'unilateral_legs',
    ),
    'lunges': LeverageNodeMeta(
      exerciseId: 'lunges',
      grade: LeverageGrade.a,
      baseLdi: 14,
      pattern: MovementPattern.lowerBody,
      progressionId: 'bulgarian_split_squat',
      biomechanicsCue: 'Chia tải bất đối xứng trước–sau giúp cân bằng sức mạnh hai chân.',
      targetStandard: '3×12 reps mỗi bên',
    ),
    'bulgarian_split_squat': LeverageNodeMeta(
      exerciseId: 'bulgarian_split_squat',
      grade: LeverageGrade.aPlus,
      baseLdi: 19,
      pattern: MovementPattern.lowerBody,
      prerequisiteIds: ['lunges'],
      regressionId: 'lunges',
      progressionId: 'assisted_pistol_squat',
      biomechanicsCue: 'Kê cao chân sau dồn ~80% tải trọng lên chân trụ trước.',
      targetStandard: '3×12 reps mỗi bên',
      linkedSkillTreeId: 'unilateral_legs',
    ),
    'reverse_nordic_curl': LeverageNodeMeta(
      exerciseId: 'reverse_nordic_curl',
      grade: LeverageGrade.b,
      baseLdi: 22,
      pattern: MovementPattern.lowerBody,
      prerequisiteIds: ['squat'],
      regressionId: 'squat',
      progressionId: 'sissy_squat',
      biomechanicsCue: 'Tạo sức căng kéo giãn chủ động trên đùi trước giúp gia cố gân bánh chè.',
      targetStandard: '3×8 reps kiểm soát',
      linkedSkillTreeId: 'unilateral_legs',
    ),
    'assisted_pistol_squat': LeverageNodeMeta(
      exerciseId: 'assisted_pistol_squat',
      grade: LeverageGrade.aPlus,
      baseLdi: 19,
      pattern: MovementPattern.lowerBody,
      prerequisiteIds: ['bulgarian_split_squat', 'cossack_squat'],
      regressionId: 'bulgarian_split_squat',
      progressionId: 'pistol_squat',
      biomechanicsCue: 'Giảm dần lực kéo tay vào điểm vịn để chuyển trọn tải xuống 1 chân trụ.',
      targetStandard: '3×8 reps mỗi bên',
      linkedSkillTreeId: 'unilateral_legs',
    ),
    'pistol_squat': LeverageNodeMeta(
      exerciseId: 'pistol_squat',
      grade: LeverageGrade.b,
      baseLdi: 25,
      pattern: MovementPattern.lowerBody,
      prerequisiteIds: ['assisted_pistol_squat'],
      regressionId: 'assisted_pistol_squat',
      progressionId: 'shrimp_squat',
      biomechanicsCue: 'Mốc chuẩn chân đơn Calisthenics: 100% tải trọng + đòi hỏi lực nén hông giữ chân duỗi.',
      targetStandard: '3×5–8 reps mỗi chân',
      linkedSkillTreeId: 'unilateral_legs',
    ),
    'sissy_squat': LeverageNodeMeta(
      exerciseId: 'sissy_squat',
      grade: LeverageGrade.bPlus,
      baseLdi: 29,
      pattern: MovementPattern.lowerBody,
      prerequisiteIds: ['reverse_nordic_curl'],
      regressionId: 'reverse_nordic_curl',
      progressionId: 'shrimp_squat',
      biomechanicsCue: 'Đẩy gối xa về trước tối đa hóa cánh tay đòn tại khớp gối để cô lập đùi trước.',
      targetStandard: '3×8 reps êm',
    ),
    'shrimp_squat': LeverageNodeMeta(
      exerciseId: 'shrimp_squat',
      grade: LeverageGrade.c,
      baseLdi: 39,
      pattern: MovementPattern.lowerBody,
      prerequisiteIds: ['pistol_squat'],
      regressionId: 'pistol_squat',
      progressionId: 'dragon_squat',
      biomechanicsCue: 'Giữ bàn chân sau sát mông khiến trọng tâm lùi xa hơn, tăng mạnh tải đùi trước và mông.',
      targetStandard: '3×6 reps mỗi bên',
      linkedSkillTreeId: 'unilateral_legs',
    ),
    'nordic_hamstring_negative': LeverageNodeMeta(
      exerciseId: 'nordic_hamstring_negative',
      grade: LeverageGrade.bPlus,
      baseLdi: 31,
      pattern: MovementPattern.lowerBody,
      isStraightArmOrHorizontalLever: true,
      prerequisiteIds: ['single_leg_glute_bridge'],
      regressionId: 'single_leg_glute_bridge',
      progressionId: 'nordic_hamstring_curl',
      biomechanicsCue: 'Cánh tay đòn thân trên tăng dần khi ngả về trước giúp rèn gân kheo chống chấn thương.',
      targetStandard: '3×6 reps hạ 4 giây',
      linkedSkillTreeId: 'unilateral_legs',
    ),
    'nordic_hamstring_curl': LeverageNodeMeta(
      exerciseId: 'nordic_hamstring_curl',
      grade: LeverageGrade.d,
      baseLdi: 60,
      pattern: MovementPattern.lowerBody,
      isStraightArmOrHorizontalLever: true,
      prerequisiteIds: ['nordic_hamstring_negative'],
      regressionId: 'nordic_hamstring_negative',
      biomechanicsCue: 'Gân kheo tự kéo nâng trọn trọng lượng thân trên theo đòn bẩy dài từ đầu gối.',
      targetStandard: '3×5 reps không dùng tay',
      linkedSkillTreeId: 'unilateral_legs',
    ),
    'dragon_squat': LeverageNodeMeta(
      exerciseId: 'dragon_squat',
      grade: LeverageGrade.dPlus,
      baseLdi: 72,
      pattern: MovementPattern.lowerBody,
      prerequisiteIds: ['shrimp_squat', 'cossack_squat'],
      regressionId: 'shrimp_squat',
      biomechanicsCue: 'Kết hợp sức mạnh chân đơn đáy sâu với kiểm soát xoay hông và độ dẻo cổ chân cực cao.',
      targetStandard: '3×5 reps mỗi chân',
      linkedSkillTreeId: 'unilateral_legs',
    ),
  };

  /// Lấy siêu dữ liệu đòn bẩy của bất kỳ `ExerciseItem` nào (đảm bảo bao phủ 100% catalog).
  static LeverageNodeMeta metaFor(ExerciseItem exercise) {
    final curated = _curated[exercise.id];
    if (curated != null) return curated;
    return _inferMeta(exercise);
  }

  /// Tra cứu siêu dữ liệu đòn bẩy theo `exerciseId` (trả `null` nếu ID không tồn tại).
  static LeverageNodeMeta? metaForId(String exerciseId) {
    final curated = _curated[exerciseId];
    if (curated != null) return curated;
    final item = ExerciseCatalogSource.instance.byId(exerciseId);
    if (item == null) return null;
    return _inferMeta(item);
  }

  /// Suy luận khoa học cho các bài tập bổ trợ / cardio chưa nằm trong bảng chuỗi chính.
  static LeverageNodeMeta _inferMeta(ExerciseItem e) {
    final pattern = switch (e.muscleGroup) {
      'Ngực' => MovementPattern.horizontalPush,
      'Cánh tay' => e.id.contains('pull') || e.id.contains('curl')
          ? MovementPattern.verticalPull
          : MovementPattern.horizontalPush,
      'Vai & Lưng' => e.id.contains('push') || e.id.contains('pike') || e.id.contains('handstand')
          ? MovementPattern.verticalPush
          : MovementPattern.verticalPull,
      'Bụng' => MovementPattern.coreCompression,
      'Chân' || 'Mông' => MovementPattern.lowerBody,
      'Cẳng tay' => MovementPattern.verticalPull,
      _ => MovementPattern.ringsAndMixed,
    };

    final baseLdi = switch (e.difficulty) {
      WorkoutIntensity.light => (e.met * 2.2).round().clamp(8, 19),
      WorkoutIntensity.moderate => (e.met * 3.8).round().clamp(20, 42),
      WorkoutIntensity.intense => (e.met * 6.0).round().clamp(40, 88),
    };
    final eqLower = e.equipment.toLowerCase();
    final isHomeFriendly = !eqLower.contains('vòng treo') &&
        !eqLower.contains('gymnastic') &&
        !eqLower.contains('cột dọc') &&
        !eqLower.contains('straps') &&
        !eqLower.contains('nệm an toàn');

    final isLever = e.id.contains('lever') ||
        e.id.contains('planche') ||
        e.id.contains('flag') ||
        e.id.contains('cross') ||
        e.id.contains('maltese') ||
        e.id.contains('victorian') ||
        e.id.contains('hold');

    return LeverageNodeMeta(
      exerciseId: e.id,
      grade: LeverageGrade.fromLdi(baseLdi),
      baseLdi: baseLdi,
      pattern: pattern,
      isStraightArmOrHorizontalLever: isLever,
      homeFriendly: isHomeFriendly,
      biomechanicsCue: isLever
          ? 'Động tác giữ tĩnh nhạy với chiều dài cánh tay đòn và khả năng khóa trục cơ lõi.'
          : 'Tập trung biên độ đầy đủ và kiểm soát nhịp hạ 2 giây để tối ưu sức mạnh tương đối.',
      targetStandard: e.defaultReps.isNotEmpty
          ? '3×${e.defaultReps} chuẩn form'
          : '3×10 reps chuẩn',
    );
  }

  /// Trả về danh sách các bài tập tiên quyết tồn tại thật trong catalog.
  static List<ExerciseItem> prerequisitesOf(String exerciseId) {
    final meta = metaForId(exerciseId);
    if (meta == null) return const [];
    return [
      for (final id in meta.prerequisiteIds)
        if (ExerciseCatalogSource.instance.byId(id) != null)
          ExerciseCatalogSource.instance.byId(id)!,
    ];
  }

  /// Trả về bài tập dễ hơn (regression) nếu có.
  static ExerciseItem? regressionOf(String exerciseId) {
    final id = metaForId(exerciseId)?.regressionId;
    if (id == null) return null;
    return ExerciseCatalogSource.instance.byId(id);
  }

  /// Trả về bài tập nâng cấp kế tiếp (progression) nếu có.
  static ExerciseItem? progressionOf(String exerciseId) {
    final id = metaForId(exerciseId)?.progressionId;
    if (id == null) return null;
    return ExerciseCatalogSource.instance.byId(id);
  }

  /// Gợi ý bài "Mục tiêu kế tiếp" vừa tầm cho từng trụ cột dựa trên cấp độ hiện tại của người dùng.
  static ExerciseItem? recommendedNextFor(
    LeveragePillar pillar,
    LeverageGrade userGrade,
  ) {
    final chain = chains.where((c) => c.pillar == pillar).firstOrNull;
    if (chain == null) return null;
    for (final id in chain.exerciseIds) {
      final ex = ExerciseCatalogSource.instance.byId(id);
      if (ex == null) continue;
      final meta = metaFor(ex);
      if (meta.grade.index > userGrade.index) {
        return ex;
      }
    }
    final lastId = chain.exerciseIds.last;
    return ExerciseCatalogSource.instance.byId(lastId);
  }

  /// Lọc toàn bộ chuỗi theo trụ cột hoặc điều kiện tập tại nhà.
  static List<LeverageChainDefinition> filterChains({
    LeveragePillar? pillar,
  }) {
    if (pillar == null) return chains;
    return chains.where((c) => c.pillar == pillar).toList();
  }

  /// 4 Sơ đồ cây phân nhánh trực quan (tầng gốc → tách 2 nhánh chuyên sâu song song).
  static const List<VisualSkillTreeDefinition> visualTrees = [
    VisualSkillTreeDefinition(
      pillar: LeveragePillar.push,
      title: 'Cây Đẩy',
      leftBranchLabel: 'Ngang & Planche',
      rightBranchLabel: 'Dọc & Handstand',
      tiers: [
        VisualTreeTier(['wall_pushups']),
        VisualTreeTier(['knee_pushups']),
        VisualTreeTier(['pushups']),
        VisualTreeTier(['diamond_pushup', 'pike_pushups']),
        VisualTreeTier(['planche_lean_hold', 'elevated_pike_pushup']),
        VisualTreeTier(['pseudo_planche_pushup', 'wall_handstand_hold']),
        VisualTreeTier(['tuck_planche_hold', 'wall_hspu']),
        VisualTreeTier(['adv_tuck_planche_hold', 'freestanding_handstand']),
        VisualTreeTier(['straddle_planche', 'freestanding_hspu']),
        VisualTreeTier(['full_planche', 'ninety_degree_pushup']),
        VisualTreeTier(['maltese_hold', 'one_arm_planche_hold']),
      ],
    ),
    VisualSkillTreeDefinition(
      pillar: LeveragePillar.pull,
      title: 'Cây Kéo',
      leftBranchLabel: 'Muscle-Up & 1 Tay',
      rightBranchLabel: 'Back & Front Lever',
      tiers: [
        VisualTreeTier(['dead_hang']),
        VisualTreeTier(['australian_pullup']),
        VisualTreeTier(['negative_pullup']),
        VisualTreeTier(['strict_pullup']),
        VisualTreeTier(['chest_to_bar_pullup', 'skin_the_cat']),
        VisualTreeTier(['lsit_pullup', 'tuck_back_lever']),
        VisualTreeTier(['bar_muscle_up', 'tuck_front_lever']),
        VisualTreeTier(['archer_pullup', 'adv_tuck_front_lever']),
        VisualTreeTier(['typewriter_pullup', 'straddle_front_lever']),
        VisualTreeTier(['assisted_oap', 'full_front_lever']),
        VisualTreeTier(['one_arm_pullup', 'front_lever_pullup']),
      ],
    ),
    VisualSkillTreeDefinition(
      pillar: LeveragePillar.core,
      title: 'Cây Lõi',
      leftBranchLabel: 'L-Sit → Manna',
      rightBranchLabel: 'Dragon & Cờ người',
      tiers: [
        VisualTreeTier(['dead_bug']),
        VisualTreeTier(['plank']),
        VisualTreeTier(['hollow_body_hold']),
        VisualTreeTier(['seated_pike_compression', 'hanging_leg_raise']),
        VisualTreeTier(['tuck_lsit', 'tuck_dragon_flag']),
        VisualTreeTier(['one_leg_lsit', 'dragon_flag_negative']),
        VisualTreeTier(['lsit_hold', 'straddle_dragon_flag']),
        VisualTreeTier(['vsit_hold', 'dragon_flag']),
        VisualTreeTier(['manna_hold', 'human_flag_hold']),
      ],
    ),
    VisualSkillTreeDefinition(
      pillar: LeveragePillar.legs,
      title: 'Cây Chân',
      leftBranchLabel: 'Squat 1 chân',
      rightBranchLabel: 'Gối & Gân kheo',
      tiers: [
        VisualTreeTier(['squat']),
        VisualTreeTier(['lunges']),
        VisualTreeTier(['bulgarian_split_squat']),
        VisualTreeTier(['cossack_squat', 'glute_bridge']),
        VisualTreeTier(['assisted_pistol_squat', 'reverse_nordic_curl']),
        VisualTreeTier(['pistol_squat', 'nordic_hamstring_negative']),
        VisualTreeTier(['shrimp_squat', 'sissy_squat']),
        VisualTreeTier(['dragon_squat', 'nordic_hamstring_curl']),
      ],
    ),
  ];

  /// Tìm sơ đồ cây phân nhánh tương ứng với 1 trụ cột.
  static VisualSkillTreeDefinition visualTreeFor(LeveragePillar pillar) =>
      visualTrees.firstWhere((t) => t.pillar == pillar);

  /// Sinh buổi tập cụ thể gồm 4 động tác xoay quanh bất kỳ nút bài tập nào trên sơ đồ cây.
  static CalisthenicsPresetWorkout buildSessionForExercise(
    ExerciseItem target,
  ) {
    final meta = metaFor(target);
    final warmupId = switch (meta.pillar) {
      LeveragePillar.push => 'wrist_mobility_flow',
      LeveragePillar.pull => 'active_scapular_hang',
      LeveragePillar.core => 'active_pike_stretch',
      LeveragePillar.legs => 'cossack_squat',
    };
    final supportId = switch (meta.pillar) {
      LeveragePillar.push => 'scapular_pushup',
      LeveragePillar.pull => 'hollow_body_hold',
      LeveragePillar.core => 'dead_bug',
      LeveragePillar.legs => 'glute_bridge',
    };

    final seen = <String>{};
    final drills = <ConfiguredExercise>[];

    void addId(String id, {String? customReps}) {
      if (!seen.add(id)) return;
      final ex = ExerciseCatalogSource.instance.byId(id);
      if (ex == null) return;
      final m = metaFor(ex);
      drills.add(
        ConfiguredExercise(
          exerciseId: ex.id,
          name: ex.name,
          reps: customReps ?? (ex.defaultReps.isNotEmpty ? ex.defaultReps : m.targetStandard),
          imageAsset: ex.imageAsset,
          muscleGroup: ex.muscleGroup,
          met: ex.met,
        ),
      );
    }

    addId(warmupId);
    addId(target.id);
    final reg = regressionOf(target.id);
    if (reg != null) {
      addId(reg.id);
    } else {
      for (final pid in meta.prerequisiteIds) {
        addId(pid);
        if (drills.length >= 3) break;
      }
    }
    addId(supportId);
    if (drills.length < 4) {
      for (final pid in meta.prerequisiteIds) {
        addId(pid);
        if (drills.length >= 4) break;
      }
    }
    if (drills.length < 4) {
      final fallbacks = switch (meta.pillar) {
        LeveragePillar.push => const [
            'wrist_mobility_flow',
            'scapular_pushup',
            'pushups',
            'hollow_body_hold',
          ],
        LeveragePillar.pull => const [
            'dead_hang',
            'active_scapular_hang',
            'australian_pullup',
            'hollow_body_hold',
          ],
        LeveragePillar.core => const [
            'active_pike_stretch',
            'dead_bug',
            'plank',
            'hollow_body_hold',
          ],
        LeveragePillar.legs => const [
            'cossack_squat',
            'squat',
            'glute_bridge',
            'calf_raises',
          ],
      };
      for (final fid in fallbacks) {
        addId(fid);
        if (drills.length >= 4) break;
      }
    }

    return CalisthenicsPresetWorkout(
      id: 'tree-session-${target.id}',
      title: 'Tập ${target.name}',
      subtitle: '${drills.length} bài tập xoay quanh mốc ${meta.grade.label}',
      category: target.muscleGroup,
      intensity: target.difficulty,
      restSeconds: target.difficulty == WorkoutIntensity.intense ? 60 : 45,
      exercises: drills.take(4).toList(),
    );
  }
}

/// Một tầng ngang trong Sơ đồ cây phân nhánh (1 nút thân hoặc 2 nút rẽ nhánh).
class VisualTreeTier {
  const VisualTreeTier(this.nodeIds);
  final List<String> nodeIds;
}

/// Định nghĩa 1 cây kỹ năng trực quan cho `LeverageRoadmapScreen`.
class VisualSkillTreeDefinition {
  const VisualSkillTreeDefinition({
    required this.pillar,
    required this.title,
    required this.leftBranchLabel,
    required this.rightBranchLabel,
    required this.tiers,
  });

  final LeveragePillar pillar;
  final String title;
  final String leftBranchLabel;
  final String rightBranchLabel;
  final List<VisualTreeTier> tiers;
}
