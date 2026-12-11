import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/workout.dart';
import '../utils/workout_calculator.dart';

export '../models/workout.dart'
    show kUnifiedWorkoutImage, resolveMovementImage, resolveMuscleLevelImage;

/// Ngoại lệ có thông báo tiếng Việt khi tra cứu bài tập trực tuyến thất bại.
class ExerciseApiException implements Exception {
  const ExerciseApiException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// Kho từ điển 52 động tác chuẩn tại nhà, phân theo 8 nhóm cơ / vận động,
/// kèm hướng dẫn từng bước, cách hít thở và lỗi thường gặp.
class ExerciseCatalogSource {
  ExerciseCatalogSource._();

  static final ExerciseCatalogSource instance = ExerciseCatalogSource._();

  static const List<String> muscleGroups = [
    'Bụng',
    'Cánh tay',
    'Cẳng tay',
    'Ngực',
    'Chân',
    'Mông',
    'Vai & Lưng',
    'Toàn thân',
  ];

  List<ExerciseItem> get all => _builtInExercises;

  List<ExerciseItem> byMuscle(String muscleGroup) {
    final mapped = switch (muscleGroup) {
      'Sức bền' || 'Đốt mỡ' || 'Tim mạch' || 'Tăng cơ' => 'Toàn thân',
      'Thư giãn' || 'Kéo xà (Pull)' => 'Vai & Lưng',
      'Hít đất & Dip (Push)' => 'Ngực',
      'Gập bụng (Core)' => 'Bụng',
      'Tập chân (Legs)' => 'Chân',
      _ => muscleGroup,
    };
    final items =
        _builtInExercises.where((e) => e.muscleGroup == mapped).toList();
    return items.isNotEmpty
        ? items
        : _builtInExercises.where((e) => e.muscleGroup == 'Bụng').toList();
  }

  /// Chọn danh sách động tác gộp cả bài nền tảng & Calisthenics đúng theo cấp độ.
  List<ExerciseItem> forWorkout(
    String category,
    WorkoutIntensity intensity, {
    int? count,
  }) {
    const curatedPillarIds = <String, List<String>>{
      'Kéo xà (Pull)': [
        'australian_pullup',
        'strict_pullup',
        'chin_up',
        'wide_pullup',
        'commando_pullup',
        'archer_pullup',
        'explosive_chest_pullup',
      ],
      'Hít đất & Dip (Push)': [
        'pushups',
        'wide_pushups',
        'diamond_pushup',
        'decline_pushup',
        'parallel_bar_dip',
        'straight_bar_dip',
        'archer_pushup',
        'korean_dip',
        'pseudo_planche_pushup',
        'explosive_clap_pushup',
      ],
      'Gập bụng (Core)': [
        'abs_crunch',
        'plank',
        'hollow_body_hold',
        'leg_raises',
        'hanging_leg_raise',
        'windshield_wiper',
        'lsit_hold',
        'dragon_flag',
      ],
      'Tập chân (Legs)': [
        'squat',
        'lunges',
        'jump_squats',
        'bulgarian_split_squat',
        'assisted_pistol_squat',
        'pistol_squat',
        'shrimp_squat',
      ],
    };
    final pillar = curatedPillarIds[category];
    if (pillar != null) {
      final byId = {for (final e in _builtInExercises) e.id: e};
      final pool = [
        for (final id in pillar)
          if (byId.containsKey(id)) byId[id]!,
      ];
      final exact = pool.where((e) => e.difficulty == intensity).toList();
      final ordered = [
        ...exact,
        ...pool.where((e) => e.difficulty != intensity),
      ];
      final target = count ?? (intensity == WorkoutIntensity.light ? 4 : 5);
      return ordered.take(target).toList();
    }

    if (category == 'Sức bền' || category == 'Tăng cơ') {
      const pushPullCore = [
        'strict_pullup',
        'parallel_bar_dip',
        'pushups',
        'diamond_pushup',
        'abs_crunch',
        'squat',
      ];
      final byId = {for (final e in _builtInExercises) e.id: e};
      final picked = [
        for (final id in pushPullCore)
          if (byId.containsKey(id)) byId[id]!,
      ];
      if (picked.isNotEmpty) return picked.take(count ?? 5).toList();
    }

    final pool = byMuscle(category);
    final exact = pool.where((e) => e.difficulty == intensity).toList();
    // Ưu tiên động tác đúng cấp độ (bao gồm cả hít đất, kéo xà, squat, gập bụng mới),
    // đảo thứ tự nhẹ để các bài Calisthenics đặc trưng xuất hiện tự nhiên.
    final prioritized = [
      ...exact.reversed,
      ...pool.where((e) => e.difficulty != intensity),
    ];
    final targetCount = count ??
        (intensity == WorkoutIntensity.light
            ? 4
            : intensity == WorkoutIntensity.moderate
                ? 5
                : 6);
    return prioritized.take(targetCount).toList();
  }

  ExerciseItem? findByNameOrId(String query) {
    final norm = WorkoutCalculator.normalizeVietnamese(query);
    for (final e in _builtInExercises) {
      if (e.id.toLowerCase() == query.toLowerCase() ||
          WorkoutCalculator.normalizeVietnamese(e.name) == norm) {
        return e;
      }
    }
    return null;
  }

  /// Tìm kiếm cục bộ không phân biệt dấu tiếng Việt, lọc theo nhóm cơ & độ khó.
  List<ExerciseItem> search({
    String keyword = '',
    String? muscleGroup,
    WorkoutIntensity? difficulty,
  }) {
    final q = WorkoutCalculator.normalizeVietnamese(keyword);
    return _builtInExercises.where((item) {
      if (muscleGroup != null &&
          muscleGroup.isNotEmpty &&
          muscleGroup != 'Tất cả' &&
          item.muscleGroup != muscleGroup) {
        return false;
      }
      if (difficulty != null && item.difficulty != difficulty) {
        return false;
      }
      if (q.isEmpty) return true;
      final hay = WorkoutCalculator.normalizeVietnamese(
        '${item.name} ${item.englishName} ${item.muscleGroup} '
        '${item.secondaryMuscles.join(' ')}',
      );
      return hay.contains(q);
    }).toList();
  }

  static final List<ExerciseItem> _builtInExercises = [
    // ── 1. BỤNG (6 bài) ──────────────────────────────────────────────────────
    ExerciseItem(
      id: 'abs_crunch',
      name: 'Gập bụng cơ bản',
      englishName: 'Abdominal Crunch',
      muscleGroup: 'Bụng',
      secondaryMuscles: ['Cơ bụng trên', 'Cơ liên sườn'],
      defaultReps: 'x15',
      met: 4.5,
      difficulty: WorkoutIntensity.light,
      imageAsset: resolveMovementImage('abs_crunch'),
      steps: [
        'Nằm ngửa trên thảm, gập gối 90 độ, hai bàn chân đặt phẳng trên sàn.',
        'Đặt nhẹ các đầu ngón tay sau thái dương, mở rộng khuỷu tay sang hai bên.',
        'Siết cơ bụng, cuộn nhẹ vai và lưng trên rời khỏi sàn khoảng 10–15 cm.',
        'Giữ 1 giây ở đỉnh nhịp co cơ rồi hạ xuống chậm có kiểm soát.',
      ],
      breathingTip: 'Thở ra bằng miệng khi cuộn người lên, hít vào bằng mũi khi hạ xuống.',
      commonMistake: 'Dùng tay kéo gập cổ về phía trước gây mỏi đốt sống cổ.',
    ),
    ExerciseItem(
      id: 'plank',
      name: 'Plank',
      englishName: 'Forearm Plank',
      muscleGroup: 'Bụng',
      secondaryMuscles: ['Cơ lõi sâu', 'Vai', 'Lưng dưới'],
      defaultReps: '00:30',
      met: 4.8,
      difficulty: WorkoutIntensity.light,
      imageAsset: resolveMovementImage('plank'),
      steps: [
        'Chống hai cẳng tay xuống thảm, khuỷu tay đặt vuông góc ngay dưới vai.',
        'Duỗi thẳng hai chân ra sau, chống mũi chân, giữ đầu – lưng – mông tạo thành một đường thẳng.',
        'Siết chặt cơ bụng và cơ mông, mắt nhìn xuống khoảng trống giữa hai bàn tay.',
      ],
      breathingTip: 'Hít thở đều và sâu, không nín thở trong suốt thời gian giữ tư thế.',
      commonMistake: 'Võng lưng dưới xuống sàn hoặc đẩy mông nhô quá cao.',
    ),
    ExerciseItem(
      id: 'mountain_climbers',
      name: 'Leo núi',
      englishName: 'Mountain Climbers',
      muscleGroup: 'Bụng',
      secondaryMuscles: ['Tim mạch', 'Vai', 'Cơ gập hông'],
      defaultReps: 'x20',
      met: 8.0,
      difficulty: WorkoutIntensity.intense,
      imageAsset: resolveMovementImage('mountain_climbers'),
      steps: [
        'Bắt đầu ở tư thế Plank cao (chống thẳng hai bàn tay dưới vai).',
        'Kéo nhanh một đầu gối về phía ngực trong khi giữ lưng phẳng.',
        'Đổi chân liên tục nhịp nhàng như đang chạy tại chỗ trên sàn.',
      ],
      breathingTip: 'Hít thở nhịp nhàng theo tốc độ đổi chân, giữ bụng luôn gồng chặt.',
      commonMistake: 'Nhún nảy hông lên cao khiến lực không vào cơ bụng.',
    ),
    ExerciseItem(
      id: 'heel_touches',
      name: 'Chạm gót chân',
      englishName: 'Heel Touches',
      muscleGroup: 'Bụng',
      secondaryMuscles: ['Cơ liên sườn hai bên'],
      defaultReps: 'x26',
      met: 4.2,
      difficulty: WorkoutIntensity.light,
      imageAsset: resolveMovementImage('heel_touches'),
      steps: [
        'Nằm ngửa, co gối, hai bàn chân mở rộng bằng hông gần mông.',
        'Nâng nhẹ hai bả vai rời sàn, hai tay duỗi dọc theo thân người.',
        'Nghiêng sườn sang phải để bàn tay phải chạm gót chân phải, sau đó đổi sang trái.',
      ],
      breathingTip: 'Thở ra mỗi lần chạm gót, hít vào khi về giữa.',
      commonMistake: 'Đặt gót chân quá sát mông làm giảm biên độ co cơ liên sườn.',
    ),
    ExerciseItem(
      id: 'russian_twist',
      name: 'Vặn người chéo',
      englishName: 'Russian Twist',
      muscleGroup: 'Bụng',
      secondaryMuscles: ['Cơ chéo bụng', 'Lưng dưới'],
      defaultReps: 'x20',
      met: 5.5,
      difficulty: WorkoutIntensity.moderate,
      imageAsset: resolveMovementImage('russian_twist'),
      steps: [
        'Ngồi trên thảm, gập gối, ngả lưng ra sau góc 45 độ giữ cột sống thẳng.',
        'Đan hai bàn tay trước ngực, có thể nhấc nhẹ gót chân khỏi sàn để tăng độ khó.',
        'Xoay toàn bộ thân trên sang trái rồi sang phải một cách kiểm soát.',
      ],
      breathingTip: 'Thở ra khi xoay sang mỗi bên, hít vào khi qua vị trí trung tâm.',
      commonMistake: 'Chỉ vung hai cánh tay qua lại mà không xoay lồng ngực và vai.',
    ),
    ExerciseItem(
      id: 'leg_raises',
      name: 'Nâng chân',
      englishName: 'Lying Leg Raises',
      muscleGroup: 'Bụng',
      secondaryMuscles: ['Cơ bụng dưới', 'Đùi trước'],
      defaultReps: 'x12',
      met: 5.2,
      difficulty: WorkoutIntensity.moderate,
      imageAsset: resolveMovementImage('leg_raises'),
      steps: [
        'Nằm ngửa thẳng người, đặt hai bàn tay úp xuống dưới mông để bảo vệ thắt lưng.',
        'Khép hai chân thẳng, từ từ nâng lên vuông góc 90 độ với sàn.',
        'Hạ chậm hai chân xuống cách sàn khoảng 10 cm rồi lặp lại, ép chặt lưng dưới xuống thảm.',
      ],
      breathingTip: 'Thở ra khi nâng chân lên, hít vào chậm khi hạ chân xuống.',
      commonMistake: 'Để lưng dưới cong nhấc khỏi thảm khi hạ chân thấp.',
    ),

    // ── 2. CÁNH TAY (6 bài) ──────────────────────────────────────────────────
    ExerciseItem(
      id: 'wall_pushups',
      name: 'Chống đẩy vào tường',
      englishName: 'Wall Push-ups',
      muscleGroup: 'Cánh tay',
      secondaryMuscles: ['Ngực', 'Vai trước'],
      defaultReps: 'x15',
      met: 3.8,
      difficulty: WorkoutIntensity.light,
      imageAsset: resolveMovementImage('wall_pushups'),
      steps: [
        'Đứng cách tường khoảng một sải tay, đặt hai lòng bàn tay lên tường ngang tầm vai.',
        'Gập khuỷu tay đưa ngực tiến gần tường, thân người giữ thẳng từ đầu đến gót.',
        'Đẩy mạnh lòng bàn tay đưa người về vị trí ban đầu.',
      ],
      breathingTip: 'Hít vào khi hạ ngực gần tường, thở ra khi đẩy ra.',
      commonMistake: 'Dang khuỷu tay ngang 90 độ gây mỏi khớp vai.',
    ),
    ExerciseItem(
      id: 'straight_punches',
      name: 'Đấm thẳng',
      englishName: 'Straight Shadow Punches',
      muscleGroup: 'Cánh tay',
      secondaryMuscles: ['Vai', 'Tim mạch', 'Cơ liên sườn'],
      defaultReps: '00:30',
      met: 6.2,
      difficulty: WorkoutIntensity.moderate,
      imageAsset: resolveMovementImage('straight_punches'),
      steps: [
        'Đứng chân rộng bằng vai, gối hơi chùng, hai nắm tay thủ trước cằm.',
        'Đấm nhanh và dứt khoát tay phải thẳng ra trước ngang tầm vai, xoay nhẹ hông.',
        'Thu tay về ngay lập tức và đấm tay trái liên hoàn.',
      ],
      breathingTip: 'Thở hắt nhẹ theo từng cú đấm nhanh.',
      commonMistake: 'Duỗi khóa cứng khớp khuỷu tay ở cuối cú đấm.',
    ),
    ExerciseItem(
      id: 'arm_curls',
      name: 'Cuốn tay không tạ',
      englishName: 'Isometric Bicep Curls',
      muscleGroup: 'Cánh tay',
      secondaryMuscles: ['Bắp tay trước', 'Cẳng tay'],
      defaultReps: 'x15',
      met: 3.8,
      difficulty: WorkoutIntensity.light,
      imageAsset: resolveMovementImage('arm_curls'),
      steps: [
        'Đứng thẳng, ép sát hai khuỷu tay vào mạn sườn, nắm chặt hai bàn tay.',
        'Chủ động gồng cứng cơ bắp tay trước và cuốn nắm tay lên sát vai.',
        'Siết chặt cơ ở đỉnh 1 giây rồi hạ chậm xuống có lực kháng tự thân.',
      ],
      breathingTip: 'Thở ra khi cuốn tay lên, hít vào khi duỗi xuống.',
      commonMistake: 'Đung đưa khuỷu tay ra trước thay vì cố định sát sườn.',
    ),
    ExerciseItem(
      id: 'knee_pushups',
      name: 'Chống đẩy gối',
      englishName: 'Knee Push-ups',
      muscleGroup: 'Cánh tay',
      secondaryMuscles: ['Ngực', 'Tay sau', 'Cơ lõi'],
      defaultReps: 'x10',
      met: 5.0,
      difficulty: WorkoutIntensity.moderate,
      imageAsset: resolveMovementImage('knee_pushups'),
      steps: [
        'Quỳ hai gối trên thảm, chống hai tay rộng hơn vai một chút, lưng đến gối tạo đường thẳng.',
        'Hạ ngực xuống giữa hai bàn tay với khuỷu tay khép góc 45 độ.',
        'Đẩy người lên về vị trí đầu mà không võng lưng.',
      ],
      breathingTip: 'Hít vào khi hạ xuống, thở ra mạnh khi đẩy lên.',
      commonMistake: 'Gập hông chổng mông lên cao như tư thế bò.',
    ),
    ExerciseItem(
      id: 'triceps_extensions',
      name: 'Duỗi cơ tay sau',
      englishName: 'Standing Triceps Extensions',
      muscleGroup: 'Cánh tay',
      secondaryMuscles: ['Cơ tam đầu (tay sau)', 'Vai'],
      defaultReps: 'x12',
      met: 4.5,
      difficulty: WorkoutIntensity.moderate,
      imageAsset: resolveMovementImage('triceps_extensions'),
      steps: [
        'Đứng thẳng, đan hai bàn tay đưa cao qua đầu, khép hai bắp tay gần tai.',
        'Gập khuỷu tay hạ hai bàn tay ra sau gáy.',
        'Siết cơ tay sau duỗi thẳng cánh tay trở lại đỉnh đầu.',
      ],
      breathingTip: 'Hít vào khi hạ tay sau gáy, thở ra khi duỗi thẳng lên.',
      commonMistake: 'Mở rộng hai khuỷu tay sang ngang làm giảm tác động vào tay sau.',
    ),
    ExerciseItem(
      id: 'shoulder_taps',
      name: 'Plank chạm vai',
      englishName: 'Plank Shoulder Taps',
      muscleGroup: 'Cánh tay',
      secondaryMuscles: ['Vai', 'Cơ lõi chống xoay'],
      defaultReps: 'x20',
      met: 6.0,
      difficulty: WorkoutIntensity.intense,
      imageAsset: resolveMovementImage('shoulder_taps'),
      steps: [
        'Vào tư thế Plank cao, mở hai bàn chân rộng bằng vai để giữ thăng bằng.',
        'Nhấc bàn tay phải chạm vào vai trái trong khi giữ hông đứng yên không lắc.',
        'Đặt tay về sàn và đổi sang tay trái chạm vai phải.',
      ],
      breathingTip: 'Thở đều, siết cơ bụng mỗi khi nhấc một tay khỏi sàn.',
      commonMistake: 'Lắc hông nghiêng ngả sang hai bên khi đổi tay.',
    ),

    // ── 3. CẲNG TAY (6 bài) ──────────────────────────────────────────────────
    ExerciseItem(
      id: 'wrist_curls',
      name: 'Gập cổ tay',
      englishName: 'Wrist Flexor Curls',
      muscleGroup: 'Cẳng tay',
      secondaryMuscles: ['Cơ gấp cổ tay', 'Lực nắm bàn tay'],
      defaultReps: 'x15',
      met: 3.2,
      difficulty: WorkoutIntensity.light,
      imageAsset: resolveMovementImage('wrist_curls'),
      steps: [
        'Đưa hai cẳng tay ra trước song song với sàn, lòng bàn tay ngửa lên.',
        'Nắm chặt bàn tay và gập mạnh cổ tay hướng lên trên hết biên độ.',
        'Giữ 1 giây rồi duỗi cổ tay xuống chậm rãi.',
      ],
      breathingTip: 'Hít thở tự nhiên, tập trung cảm nhận độ căng mặt trong cẳng tay.',
      commonMistake: 'Làm quá nhanh bằng quán tính mà không siết cơ.',
    ),
    ExerciseItem(
      id: 'wrist_extensions',
      name: 'Duỗi cổ tay',
      englishName: 'Wrist Extensor Raises',
      muscleGroup: 'Cẳng tay',
      secondaryMuscles: ['Cơ duỗi cổ tay ngoài'],
      defaultReps: 'x15',
      met: 3.2,
      difficulty: WorkoutIntensity.light,
      imageAsset: resolveMovementImage('wrist_extensions'),
      steps: [
        'Duỗi hai cẳng tay ra trước, lòng bàn tay úp xuống sàn.',
        'Nâng gập mu bàn tay hướng lên trên hết cỡ, giữ cẳng tay cố định.',
        'Hạ chậm về vị trí cân bằng và lặp lại.',
      ],
      breathingTip: 'Thở ra khi nâng mu bàn tay lên, hít vào khi hạ xuống.',
      commonMistake: 'Nhấc cả khuỷu tay và vai theo nhịp cổ tay.',
    ),
    ExerciseItem(
      id: 'arm_scissors',
      name: 'Kéo tay',
      englishName: 'Arm Scissors',
      muscleGroup: 'Cẳng tay',
      secondaryMuscles: ['Ngực trong', 'Vai trước'],
      defaultReps: '00:30',
      met: 4.2,
      difficulty: WorkoutIntensity.light,
      imageAsset: resolveMovementImage('arm_scissors'),
      steps: [
        'Đứng thẳng, duỗi thẳng hai tay ra trước ngang tầm vai.',
        'Bắt chéo hai cánh tay qua nhau trước ngực như lưỡi kéo (tay phải trên tay trái).',
        'Mở rộng ra hai bên rồi bắt chéo ngược lại (tay trái trên tay phải).',
      ],
      breathingTip: 'Hít thở nhịp nhàng, giữ hai cánh tay luôn ngang tầm vai.',
      commonMistake: 'Để tay trễ thấp dần xuống bụng khi mỏi.',
    ),
    ExerciseItem(
      id: 'arm_circles',
      name: 'Xoay tay',
      englishName: 'Arm Circles',
      muscleGroup: 'Cẳng tay',
      secondaryMuscles: ['Cơ vai Delta', 'Khớp vai'],
      defaultReps: '00:30',
      met: 3.8,
      difficulty: WorkoutIntensity.light,
      imageAsset: resolveMovementImage('arm_circles'),
      steps: [
        'Đứng thẳng, dang rộng hai cánh tay sang ngang tạo hình chữ T.',
        'Vẽ các vòng tròn nhỏ đều đặn về phía trước trong 15 giây.',
        'Đảo chiều xoay vòng tròn về phía sau trong 15 giây tiếp theo.',
      ],
      breathingTip: 'Hít sâu bằng mũi, thở chậm bằng miệng, thả lỏng cổ.',
      commonMistake: 'Rụt vai lên sát tai gây căng cơ cầu vai.',
    ),
    ExerciseItem(
      id: 'triceps_dips',
      name: 'Tập cơ tay sau',
      englishName: 'Bench / Floor Triceps Dips',
      muscleGroup: 'Cẳng tay',
      secondaryMuscles: ['Cơ tay sau', 'Vai trước', 'Cổ tay'],
      defaultReps: 'x8',
      met: 5.8,
      difficulty: WorkoutIntensity.intense,
      imageAsset: resolveMovementImage('triceps_dips'),
      steps: [
        'Ngồi tựa mép ghế chắc chắn hoặc sàn, hai bàn tay chống sát hông, mũi tay hướng về chân.',
        'Gập khuỷu tay hạ hông xuống cho đến khi cánh tay trên song song với sàn.',
        'Đẩy mạnh lòng bàn tay nâng người lên lại bằng lực cơ tay sau.',
      ],
      breathingTip: 'Hít vào khi hạ người xuống, thở ra khi đẩy thẳng tay.',
      commonMistake: 'Đưa lưng ra quá xa điểm tỳ làm căng khớp vai trước.',
    ),
    ExerciseItem(
      id: 'reverse_flys',
      name: 'Ép vai sau',
      englishName: 'Bent-Over Reverse Flys',
      muscleGroup: 'Cẳng tay',
      secondaryMuscles: ['Vai sau', 'Lưng trên'],
      defaultReps: '00:30',
      met: 4.5,
      difficulty: WorkoutIntensity.moderate,
      imageAsset: resolveMovementImage('reverse_flys'),
      steps: [
        'Đứng hai chân rộng bằng hông, đẩy hông ra sau, gập thân trên 45 độ giữ lưng thẳng.',
        'Hai tay buông nhẹ dưới ngực, nâng mở rộng hai cánh tay sang ngang ép chặt hai bả vai.',
        'Hạ chậm hai tay về vị trí đầu mà không thả rơi tự do.',
      ],
      breathingTip: 'Thở ra khi mở tay ép bả vai, hít vào khi hạ tay.',
      commonMistake: 'Gù tròn lưng khi cúi người.',
    ),

    // ── 4. NGỰC (6 bài) ──────────────────────────────────────────────────────
    ExerciseItem(
      id: 'pushups',
      name: 'Chống đẩy cơ bản',
      englishName: 'Standard Push-ups',
      muscleGroup: 'Ngực',
      secondaryMuscles: ['Tay sau', 'Vai trước', 'Cơ lõi'],
      defaultReps: 'x12',
      met: 6.5,
      difficulty: WorkoutIntensity.moderate,
      imageAsset: resolveMovementImage('pushups'),
      steps: [
        'Chống hai bàn tay rộng hơn vai một chút, thân người thẳng từ gót chân tới đầu.',
        'Hạ ngực xuống gần chạm sàn, khuỷu tay tạo góc 45 độ với thân người.',
        'Đẩy mạnh sàn đưa cơ thể trở lại tư thế thẳng tay.',
      ],
      breathingTip: 'Hít vào khi hạ ngực, thở ra dứt khoát khi đẩy lên.',
      commonMistake: 'Võng hông xuống thấp khiến đau thắt lưng.',
    ),
    ExerciseItem(
      id: 'wide_pushups',
      name: 'Chống đẩy rộng tay',
      englishName: 'Wide-Grip Push-ups',
      muscleGroup: 'Ngực',
      secondaryMuscles: ['Cơ ngực ngoài', 'Vai trước'],
      defaultReps: 'x10',
      met: 6.5,
      difficulty: WorkoutIntensity.intense,
      imageAsset: resolveMovementImage('wide_pushups'),
      steps: [
        'Đặt hai bàn tay rộng gấp 1,5 lần chiều rộng vai, mũi tay hơi hướng nhẹ ra ngoài.',
        'Hạ thấp ngực có kiểm soát để kéo giãn tối đa sợi cơ ngực.',
        'Ép cơ ngực đẩy thân người trở về vị trí đầu.',
      ],
      breathingTip: 'Hít vào lúc xuống, thở ra khi ép ngực đẩy lên.',
      commonMistake: 'Nhấp nửa biên độ không hạ đủ sâu.',
    ),
    ExerciseItem(
      id: 'wall_pushups_chest',
      name: 'Chống đẩy vào tường (Ngực)',
      englishName: 'Chest Wall Push-ups',
      muscleGroup: 'Ngực',
      secondaryMuscles: ['Tay sau', 'Vai'],
      defaultReps: 'x15',
      met: 3.8,
      difficulty: WorkoutIntensity.light,
      imageAsset: resolveMovementImage('wall_pushups_chest'),
      steps: [
        'Đặt hai bàn tay lên tường rộng hơn vai, đứng lùi chân ra sau khoảng 70 cm.',
        'Hạ chậm ngực tiến sát tường trong 2 giây để kích hoạt cơ ngực.',
        'Đẩy dứt khoát trở lại tư thế ban đầu.',
      ],
      breathingTip: 'Hít vào khi hạ người vào tường, thở ra khi đẩy ra.',
      commonMistake: 'Kiễng hoặc nhấc hông rời khỏi trục thẳng của cơ thể.',
    ),
    ExerciseItem(
      id: 'standing_chest_squeeze',
      name: 'Ép ngực đứng',
      englishName: 'Isometric Palm Chest Press',
      muscleGroup: 'Ngực',
      secondaryMuscles: ['Rãnh ngực trong', 'Vai trước'],
      defaultReps: '00:30',
      met: 3.8,
      difficulty: WorkoutIntensity.light,
      imageAsset: resolveMovementImage('standing_chest_squeeze'),
      steps: [
        'Đứng thẳng, chắp hai lòng bàn tay vào nhau trước giữa ngực, khuỷu tay nâng ngang.',
        'Ép mạnh hai lòng bàn tay vào nhau hết sức để cơ ngực gồng cứng.',
        'Vừa duy trì lực ép vừa đưa nhẹ hai bàn tay ra xa ngực 10 cm rồi thu về.',
      ],
      breathingTip: 'Hít thở đều, luôn giữ lực ép liên tục giữa hai lòng bàn tay.',
      commonMistake: 'Hạ thấp khuỷu tay làm giảm lực căng rãnh ngực.',
    ),
    ExerciseItem(
      id: 'incline_pushups',
      name: 'Chống đẩy dốc lên',
      englishName: 'Incline Push-ups',
      muscleGroup: 'Ngực',
      secondaryMuscles: ['Cơ ngực dưới', 'Tay sau'],
      defaultReps: 'x10',
      met: 5.2,
      difficulty: WorkoutIntensity.moderate,
      equipment: 'Ghế / Bệ cố định',
      imageAsset: resolveMovementImage('incline_pushups'),
      steps: [
        'Đặt hai bàn tay lên mép ghế hoặc giường chắc chắn, chân duỗi thẳng ra sau.',
        'Hạ ngực chạm gần mép ghế trong khi giữ lưng phẳng.',
        'Đẩy thẳng tay về vị trí xuất phát.',
      ],
      breathingTip: 'Hít vào khi hạ xuống, thở ra khi đẩy lên.',
      commonMistake: 'Chọn điểm tựa trơn trượt không cố định.',
    ),
    ExerciseItem(
      id: 'up_down_plank',
      name: 'Plank lên xuống',
      englishName: 'Commandos / Up-Down Plank',
      muscleGroup: 'Ngực',
      secondaryMuscles: ['Tay sau', 'Vai', 'Cơ lõi'],
      defaultReps: 'x10',
      met: 7.2,
      difficulty: WorkoutIntensity.intense,
      imageAsset: resolveMovementImage('up_down_plank'),
      steps: [
        'Bắt đầu từ tư thế Plank thấp trên hai cẳng tay.',
        'Chống bàn tay phải xuống sàn đẩy lên, tiếp theo chống bàn tay trái lên Plank cao.',
        'Hạ lần lượt cẳng tay phải rồi cẳng tay trái về lại Plank thấp, đổi tay dẫn ở lần kế.',
      ],
      breathingTip: 'Thở ra khi đẩy người lên Plank cao, hít vào khi hạ xuống.',
      commonMistake: 'Đánh hông mạnh sang hai bên mỗi nhịp chống lên.',
    ),

    // ── 5. CHÂN (6 bài) ──────────────────────────────────────────────────────
    ExerciseItem(
      id: 'squat',
      name: 'Squat',
      englishName: 'Bodyweight Squat',
      muscleGroup: 'Chân',
      secondaryMuscles: ['Đùi trước', 'Mông', 'Đùi sau'],
      defaultReps: 'x15',
      met: 5.5,
      difficulty: WorkoutIntensity.light,
      imageAsset: resolveMovementImage('squat'),
      steps: [
        'Đứng hai chân rộng bằng vai, mũi chân xoay nhẹ ra ngoài khoảng 15 độ.',
        'Đẩy hông ra sau và gập gối hạ người xuống như ngồi vào ghế cho tới khi đùi song song sàn.',
        'Dồn lực vào gót chân đẩy thẳng người đứng dậy, siết mông ở đỉnh.',
      ],
      breathingTip: 'Hít sâu khi hạ hông xuống, thở ra khi đứng dậy.',
      commonMistake: 'Chụm hai đầu gối vào trong (valgus) hoặc nhấc gót chân khỏi sàn.',
    ),
    ExerciseItem(
      id: 'lunges',
      name: 'Chùng chân',
      englishName: 'Forward Lunges',
      muscleGroup: 'Chân',
      secondaryMuscles: ['Đùi trước', 'Mông', 'Giữ thăng bằng'],
      defaultReps: 'x12 mỗi bên',
      met: 5.8,
      difficulty: WorkoutIntensity.moderate,
      imageAsset: resolveMovementImage('lunges'),
      steps: [
        'Đứng thẳng, hai tay chống hông, bước dài một chân về phía trước.',
        'Hạ thẳng hông xuống cho đến khi cả hai đầu gối đều tạo góc vuông 90 độ.',
        'Đạp gót chân trước về lại tư thế đứng thẳng rồi đổi chân.',
      ],
      breathingTip: 'Hít vào khi bước hạ gối, thở ra khi đạp chân thu về.',
      commonMistake: 'Bước quá ngắn làm đầu gối trước nhô quá xa mũi chân.',
    ),
    ExerciseItem(
      id: 'jumping_jacks',
      name: 'Bật nhảy tại chỗ',
      englishName: 'Jumping Jacks',
      muscleGroup: 'Chân',
      secondaryMuscles: ['Tim mạch', 'Bắp chân', 'Vai'],
      defaultReps: '00:30',
      met: 8.0,
      difficulty: WorkoutIntensity.moderate,
      imageAsset: resolveMovementImage('jumping_jacks'),
      steps: [
        'Đứng thẳng khép hai chân, hai tay xuôi sát đùi.',
        'Bật nhảy tách hai chân rộng hơn vai đồng thời vung hai tay chạm nhau trên đầu.',
        'Bật nhẹ nhàng bằng nửa bàn chân trước để thu chân và tay về vị trí đầu.',
      ],
      breathingTip: 'Thở nhịp nhàng đều đặn, tiếp đất êm bằng mũi bàn chân.',
      commonMistake: 'Tiếp đất cứng bằng cả gót chân gây dội lực lên gối.',
    ),
    ExerciseItem(
      id: 'calf_raises',
      name: 'Nâng bắp chân',
      englishName: 'Standing Calf Raises',
      muscleGroup: 'Chân',
      secondaryMuscles: ['Bắp chân sau', 'Cổ chân'],
      defaultReps: 'x20',
      met: 3.8,
      difficulty: WorkoutIntensity.light,
      imageAsset: resolveMovementImage('calf_raises'),
      steps: [
        'Đứng thẳng, hai bàn chân song song rộng bằng hông (có thể vịn nhẹ tường).',
        'Kiễng cao hết mức lên mũi bàn chân, siết chặt cơ bắp chuối trong 1 giây.',
        'Hạ chậm gót chân chạm nhẹ sàn rồi nâng lên tiếp.',
      ],
      breathingTip: 'Thở ra khi kiễng lên đỉnh, hít vào khi hạ gót.',
      commonMistake: 'Nhún quá nhanh không giữ nhịp siết ở đỉnh.',
    ),
    ExerciseItem(
      id: 'wall_sit',
      name: 'Ngồi dựa tường',
      englishName: 'Isometric Wall Sit',
      muscleGroup: 'Chân',
      secondaryMuscles: ['Đùi trước', 'Mông', 'Cơ lõi'],
      defaultReps: '00:30',
      met: 5.0,
      difficulty: WorkoutIntensity.moderate,
      imageAsset: resolveMovementImage('wall_sit'),
      steps: [
        'Áp sát toàn bộ lưng vào tường, bước hai chân ra trước khoảng 50 cm.',
        'Trượt lưng xuống tường cho đến khi đùi song song sàn và gối vuông góc 90 độ.',
        'Hai tay buông dọc tường hoặc đặt trước ngực, giữ nguyên tư thế hết giờ.',
      ],
      breathingTip: 'Hít sâu và thở chậm đều để kiểm soát cảm giác nóng cơ đùi.',
      commonMistake: 'Chống hai bàn tay tỳ lên đùi làm giảm tải bài tập.',
    ),
    ExerciseItem(
      id: 'jump_squats',
      name: 'Squat bật nhảy',
      englishName: 'Jump Squats',
      muscleGroup: 'Chân',
      secondaryMuscles: ['Sức mạnh bùng nổ', 'Mông', 'Tim mạch'],
      defaultReps: 'x10',
      met: 8.8,
      difficulty: WorkoutIntensity.intense,
      imageAsset: resolveMovementImage('jump_squats'),
      steps: [
        'Hạ người xuống tư thế Squat chuẩn với đùi song song mặt sàn.',
        'Đánh tay và bật nhảy thẳng lên cao hết sức.',
        'Tiếp đất mềm mại từ mũi bàn chân xuống gót và chuyển mượt ngay vào nhịp Squat kế tiếp.',
      ],
      breathingTip: 'Hít vào khi hạ Squat, thở mạnh ra khi bật tung lên không.',
      commonMistake: 'Tiếp đất với hai chân duỗi thẳng cứng thay vì chùng gối giảm chấn.',
    ),

    // ── 6. MÔNG (6 bài) ──────────────────────────────────────────────────────
    ExerciseItem(
      id: 'glute_bridge',
      name: 'Cầu mông',
      englishName: 'Glute Bridge',
      muscleGroup: 'Mông',
      secondaryMuscles: ['Đùi sau', 'Lưng dưới', 'Cơ sàn chậu'],
      defaultReps: 'x15',
      met: 4.5,
      difficulty: WorkoutIntensity.light,
      imageAsset: resolveMovementImage('glute_bridge'),
      steps: [
        'Nằm ngửa, co hai gối, gót chân cách mông khoảng một gang tay.',
        'Ấn mạnh hai gót chân xuống thảm, đẩy hông lên cao cho tới khi vai – hông – gối thẳng hàng.',
        'Siết chặt cơ mông 2 giây ở đỉnh rồi hạ hông xuống chậm rãi.',
      ],
      breathingTip: 'Thở ra khi đẩy hông siết mông, hít vào khi hạ xuống.',
      commonMistake: 'Ưỡn quá mức thắt lưng thay vì siết cơ mông ở đỉnh.',
    ),
    ExerciseItem(
      id: 'donkey_kicks',
      name: 'Đá chân ra sau',
      englishName: 'Donkey Kicks',
      muscleGroup: 'Mông',
      secondaryMuscles: ['Cơ mông lớn', 'Đùi sau'],
      defaultReps: 'x12 mỗi bên',
      met: 4.8,
      difficulty: WorkoutIntensity.light,
      imageAsset: resolveMovementImage('donkey_kicks'),
      steps: [
        'Chống hai bàn tay và hai đầu gối vuông góc trên thảm (tư thế cái bàn).',
        'Giữ gối phải gập 90 độ, đạp lòng bàn chân phải hướng thẳng lên trần nhà.',
        'Siết cơ mông ở đỉnh rồi hạ gối về gần sàn không chạm đất, hoàn thành đủ bên rồi đổi chân.',
      ],
      breathingTip: 'Thở ra khi đá chân lên, hít vào khi thu gối về.',
      commonMistake: 'Võng sụp lưng dưới khi đá chân quá cao.',
    ),
    ExerciseItem(
      id: 'clamshell',
      name: 'Mở hông vỏ sò (Clamshell)',
      englishName: 'Side-Lying Clamshell',
      muscleGroup: 'Mông',
      secondaryMuscles: ['Cơ mông nhỡ (hõm hông)', 'Khớp hông'],
      defaultReps: 'x15 mỗi bên',
      met: 3.8,
      difficulty: WorkoutIntensity.light,
      imageAsset: resolveMovementImage('clamshell'),
      steps: [
        'Nằm nghiêng một bên, co hai gối góc 45 độ xếp chồng lên nhau, hai bàn chân chạm nhau.',
        'Giữ hai bàn chân dính nhau, mở cao đầu gối phía trên lên như vỏ sò hé mở.',
        'Hạ chậm đầu gối về vị trí cũ mà không xoay ngửa hông ra sau.',
      ],
      breathingTip: 'Thở ra khi mở gối lên, hít vào khi khép lại.',
      commonMistake: 'Ngửa cả phần xương chậu ra sau để mở gối cao hơn.',
    ),
    ExerciseItem(
      id: 'single_leg_glute_bridge',
      name: 'Cầu mông một chân',
      englishName: 'Single-Leg Glute Bridge',
      muscleGroup: 'Mông',
      secondaryMuscles: ['Đùi sau', 'Cơ lõi cân bằng'],
      defaultReps: 'x10 mỗi bên',
      met: 6.0,
      difficulty: WorkoutIntensity.intense,
      imageAsset: resolveMovementImage('single_leg_glute_bridge'),
      steps: [
        'Nằm ngửa như tư thế Cầu mông, duỗi thẳng một chân hướng chéo lên cao.',
        'Dồn lực vào gót chân trụ, đẩy hông thẳng lên cao giữ hai bên xương chậu cân bằng.',
        'Hạ chậm có kiểm soát và thực hiện đủ số lần cho từng bên chân.',
      ],
      breathingTip: 'Thở ra khi đẩy hông lên, hít vào khi hạ xuống.',
      commonMistake: 'Để bên hông chân giơ bị sụp lệch xuống thấp.',
    ),
    ExerciseItem(
      id: 'fire_hydrants',
      name: 'Nâng gối ngang (Fire Hydrant)',
      englishName: 'Fire Hydrants',
      muscleGroup: 'Mông',
      secondaryMuscles: ['Cơ mông ngoài', 'Cơ lõi'],
      defaultReps: 'x12 mỗi bên',
      met: 4.8,
      difficulty: WorkoutIntensity.moderate,
      imageAsset: resolveMovementImage('fire_hydrants'),
      steps: [
        'Bắt đầu ở tư thế quỳ chống hai tay và hai gối vuông góc trên thảm.',
        'Giữ nguyên góc gập gối 90 độ, nâng mở đùi sang ngang cao ngang hông.',
        'Hạ chậm về vị trí đầu trong khi giữ vai và thân mình cân đối.',
      ],
      breathingTip: 'Thở ra khi nâng mở đùi sang ngang, hít vào khi hạ về.',
      commonMistake: 'Đổ dồn hết trọng tâm nghiêng hẳn sang bên chân trụ.',
    ),
    ExerciseItem(
      id: 'sumo_squat',
      name: 'Squat sumo',
      englishName: 'Sumo Squat',
      muscleGroup: 'Mông',
      secondaryMuscles: ['Đùi trong', 'Đùi trước'],
      defaultReps: 'x15',
      met: 5.8,
      difficulty: WorkoutIntensity.moderate,
      imageAsset: resolveMovementImage('sumo_squat'),
      steps: [
        'Đứng hai chân mở rộng gấp 1,5 lần vai, mũi bàn chân xoay hướng ra ngoài góc 45 độ.',
        'Giữ lưng thẳng đứng, hạ hông xuống sâu hướng đầu gối đi đúng theo hướng mũi chân.',
        'Ấn gót chân đẩy người đứng lên và siết chặt cơ mông cùng đùi trong.',
      ],
      breathingTip: 'Hít vào khi hạ xuống, thở ra khi đứng lên.',
      commonMistake: 'Đổ gập thân trên quá nhiều về phía trước.',
    ),

    // ── 7. VAI & LƯNG (10 bài) ───────────────────────────────────────────────
    ExerciseItem(
      id: 'pike_pushups',
      name: 'Đẩy vai không tạ',
      englishName: 'Pike Push-ups',
      muscleGroup: 'Vai & Lưng',
      secondaryMuscles: ['Vai trước', 'Vai giữa', 'Tay sau'],
      defaultReps: 'x12',
      met: 6.5,
      difficulty: WorkoutIntensity.intense,
      imageAsset: resolveMovementImage('pike_pushups'),
      steps: [
        'Chống tay và chân trên sàn, đẩy cao hông lên tạo hình chữ V ngược.',
        'Gập khuỷu tay hạ đỉnh đầu hướng xuống sàn ở phía trước hai bàn tay một chút.',
        'Đẩy mạnh vai đưa người trở lại đỉnh chữ V ngược.',
      ],
      breathingTip: 'Hít vào khi hạ đỉnh đầu xuống, thở ra khi đẩy vai lên.',
      commonMistake: 'Hạ trán thẳng giữa hai bàn tay làm khuỷu tay choãi ngang.',
    ),
    ExerciseItem(
      id: 'superman',
      name: 'Tư thế Siêu nhân (Superman)',
      englishName: 'Back Extension Superman',
      muscleGroup: 'Vai & Lưng',
      secondaryMuscles: ['Cơ dựng cột sống', 'Mông', 'Vai sau'],
      defaultReps: 'x12',
      met: 4.5,
      difficulty: WorkoutIntensity.light,
      imageAsset: resolveMovementImage('superman'),
      steps: [
        'Nằm sấp trên thảm, duỗi thẳng hai tay qua đầu và hai chân ra sau.',
        'Đồng thời nâng ngực, hai cánh tay và hai đùi rời khỏi thảm, mắt nhìn xuống sàn.',
        'Giữ 2 giây cảm nhận cơ dọc sống lưng co chặt rồi hạ xuống êm ái.',
      ],
      breathingTip: 'Thở ra khi nâng tay chân lên, hít vào khi hạ xuống.',
      commonMistake: 'Ngửa cổ nhìn thẳng ra trước gây chèn ép gáy.',
    ),
    ExerciseItem(
      id: 'lateral_raises',
      name: 'Nâng tay sang ngang',
      englishName: 'Standing Lateral Raises',
      muscleGroup: 'Vai & Lưng',
      secondaryMuscles: ['Vai giữa (Delta ngang)', 'Cầu vai'],
      defaultReps: 'x12',
      met: 4.0,
      difficulty: WorkoutIntensity.light,
      imageAsset: resolveMovementImage('lateral_raises'),
      steps: [
        'Đứng thẳng, hai tay hơi cong nhẹ ở khuỷu đặt hai bên đùi.',
        'Nâng hai cánh tay mở sang ngang lên ngang tầm vai, cổ tay thẳng.',
        'Hạ chậm trong 2 giây để duy trì áp lực cơ vai giữa.',
      ],
      breathingTip: 'Thở ra khi nâng tay lên ngang vai, hít vào khi hạ xuống.',
      commonMistake: 'Nâng tay cao quá vai kèm nhún cầu vai.',
    ),
    ExerciseItem(
      id: 'bird_dog',
      name: 'Tư thế Chim săn (Bird-Dog)',
      englishName: 'Bird-Dog Core & Back',
      muscleGroup: 'Vai & Lưng',
      secondaryMuscles: ['Cơ lưng sâu', 'Cơ bụng ổn định', 'Mông'],
      defaultReps: 'x10 mỗi bên',
      met: 4.0,
      difficulty: WorkoutIntensity.light,
      imageAsset: resolveMovementImage('bird_dog'),
      steps: [
        'Quỳ chống hai bàn tay dưới vai và hai gối dưới hông.',
        'Duỗi thẳng tay phải ra trước đồng thời duỗi thẳng chân trái ra sau ngang hông.',
        'Giữ thân người phẳng 2 giây rồi thu về đổi bên tay trái – chân phải.',
      ],
      breathingTip: 'Thở ra khi vươn dài tay chân, hít vào khi thu về.',
      commonMistake: 'Đá chân quá cao làm võng thắt lưng.',
    ),
    ExerciseItem(
      id: 'childs_pose',
      name: 'Tư thế Em bé giãn lưng',
      englishName: "Child's Pose Stretch",
      muscleGroup: 'Vai & Lưng',
      secondaryMuscles: ['Thư giãn cột sống', 'Khớp vai', 'Hông'],
      defaultReps: '00:30',
      met: 2.5,
      difficulty: WorkoutIntensity.light,
      imageAsset: resolveMovementImage('childs_pose'),
      steps: [
        'Quỳ trên thảm, đặt mông ngồi lùi về trên hai gót chân.',
        'Gập người vươn dài hai cánh tay ra phía trước trên mặt thảm, trán chạm nhẹ sàn.',
        'Thả lỏng toàn bộ vai, cổ và lưng dưới trong từng nhịp thở sâu.',
      ],
      breathingTip: 'Hít sâu căng lồng ngực sau lưng, thở ra thả chìm ngực xuống.',
      commonMistake: 'Gồng cứng vai thay vì để vai thư giãn hoàn toàn.',
    ),
    ExerciseItem(
      id: 'y_raises',
      name: 'Đẩy vai chữ Y',
      englishName: 'Prone / Bent Y-Raises',
      muscleGroup: 'Vai & Lưng',
      secondaryMuscles: ['Cơ cầu vai dưới', 'Cơ xoay vai'],
      defaultReps: 'x12',
      met: 4.3,
      difficulty: WorkoutIntensity.moderate,
      imageAsset: resolveMovementImage('y_raises'),
      steps: [
        'Gập nhẹ hông 45 độ giữ lưng thẳng, hai ngón cái hướng lên trên.',
        'Nâng hai cánh tay thẳng chếch góc 45 độ qua đầu tạo thành hình chữ Y.',
        'Giữ 1 giây ép bả vai xuống dưới rồi hạ tay có kiểm soát.',
      ],
      breathingTip: 'Thở ra khi nâng chữ Y, hít vào khi hạ xuống.',
      commonMistake: 'Nhún vai sát mang tai thay vì hạ xương bả vai.',
    ),
    ExerciseItem(
      id: 'cobra_stretch',
      name: 'Cobra nâng ngực',
      englishName: 'Cobra Back Stretch',
      muscleGroup: 'Vai & Lưng',
      secondaryMuscles: ['Cơ bụng kéo giãn', 'Lưng dưới'],
      defaultReps: '00:20',
      met: 2.8,
      difficulty: WorkoutIntensity.light,
      imageAsset: resolveMovementImage('cobra_stretch'),
      steps: [
        'Nằm sấp, đặt hai lòng bàn tay ngay dưới vai, khép khuỷu tay sát sườn.',
        'Ấn nhẹ bàn tay nâng lồng ngực mở rộng lên phía trước, xương chậu vẫn chạm thảm.',
        'Mở vai ra sau, giữ cổ vươn dài tự nhiên.',
      ],
      breathingTip: 'Hít sâu khi nâng mở lồng ngực, thở êm khi giữ thế.',
      commonMistake: 'Duỗi khóa thẳng tay làm nhấc bổng hông gây ép thắt lưng.',
    ),
    ExerciseItem(
      id: 'front_raises',
      name: 'Nâng tay trước',
      englishName: 'Front Shoulder Raises',
      muscleGroup: 'Vai & Lưng',
      secondaryMuscles: ['Vai trước', 'Ngực trên'],
      defaultReps: 'x12',
      met: 4.0,
      difficulty: WorkoutIntensity.light,
      imageAsset: resolveMovementImage('front_raises'),
      steps: [
        'Đứng thẳng, hai tay nắm hờ đặt trước đùi.',
        'Gồng cơ vai nâng thẳng hai cánh tay ra trước lên ngang tầm mắt.',
        'Hạ chậm xuống không dùng đà đung đưa lưng.',
      ],
      breathingTip: 'Thở ra khi nâng tay lên, hít vào khi hạ xuống.',
      commonMistake: 'Ngả lưng ra sau để lấy đà vung tay.',
    ),
    ExerciseItem(
      id: 'good_morning',
      name: 'Gập hông Good Morning',
      englishName: 'Bodyweight Good Morning',
      muscleGroup: 'Vai & Lưng',
      secondaryMuscles: ['Lưng dưới', 'Đùi sau', 'Mông'],
      defaultReps: 'x15',
      met: 4.5,
      difficulty: WorkoutIntensity.moderate,
      imageAsset: resolveMovementImage('good_morning'),
      steps: [
        'Đứng hai chân rộng bằng hông, đặt nhẹ các đầu ngón tay sau gáy mở ngực.',
        'Hơi mở nhẹ khớp gối, đẩy mông ra sau và gập thân trên song song mặt sàn giữ lưng phẳng.',
        'Siết cơ mông và đùi sau đẩy hông về trước đứng thẳng dậy.',
      ],
      breathingTip: 'Hít vào khi đẩy hông gập người, thở ra khi đứng thẳng.',
      commonMistake: 'Cong tròn lưng thay vì gập ở bản lề khớp hông.',
    ),
    ExerciseItem(
      id: 'opposite_arm_leg_raise',
      name: 'Nâng tay chân đối diện nằm sấp',
      englishName: 'Contralateral Swimmers',
      muscleGroup: 'Vai & Lưng',
      secondaryMuscles: ['Lưng giữa', 'Mông', 'Vai sau'],
      defaultReps: 'x12',
      met: 4.6,
      difficulty: WorkoutIntensity.moderate,
      imageAsset: resolveMovementImage('opposite_arm_leg_raise'),
      steps: [
        'Nằm sấp vươn thẳng hai tay qua đầu.',
        'Nâng tay phải và chân trái rời khỏi thảm, giữ 1 giây rồi đổi sang tay trái – chân phải.',
        'Thực hiện luân phiên mượt mà giữ cổ trung tính.',
      ],
      breathingTip: 'Thở đều đặn theo từng nhịp đổi bên.',
      commonMistake: 'Giật mạnh cổ mỗi lần nhấc tay.',
    ),

    // ── 8. TOÀN THÂN / CARDIO ĐỐT MỠ (6 bài) ─────────────────────────────────
    ExerciseItem(
      id: 'burpees',
      name: 'Burpee đốt mỡ toàn thân',
      englishName: 'Full Body Burpees',
      muscleGroup: 'Toàn thân',
      secondaryMuscles: ['Tim mạch', 'Ngực', 'Chân', 'Cơ lõi'],
      defaultReps: 'x10',
      met: 9.5,
      difficulty: WorkoutIntensity.intense,
      imageAsset: resolveMovementImage('burpees'),
      steps: [
        'Từ tư thế đứng, hạ người chống hai bàn tay xuống sàn trước mũi chân.',
        'Bật hai chân ra sau về tư thế Plank cao giữ bụng siết chặt.',
        'Bật thu hai chân về gần tay rồi bật nhảy thẳng lên cao vỗ tay qua đầu.',
      ],
      breathingTip: 'Hít vào khi xuống Plank, thở mạnh ra khi bật nhảy lên.',
      commonMistake: 'Thả sụp hông khi bật chân ra sau.',
    ),
    ExerciseItem(
      id: 'high_knees',
      name: 'Chạy nâng cao đùi tại chỗ',
      englishName: 'High Knees',
      muscleGroup: 'Toàn thân',
      secondaryMuscles: ['Tim mạch', 'Bụng dưới', 'Đùi'],
      defaultReps: '00:30',
      met: 8.5,
      difficulty: WorkoutIntensity.intense,
      imageAsset: resolveMovementImage('high_knees'),
      steps: [
        'Đứng thẳng, chạy nhanh tại chỗ đồng thời nâng đầu gối cao ngang thắt lưng.',
        'Đánh tay mạnh theo nhịp chạy và tiếp đất nhẹ bằng nửa trước bàn chân.',
      ],
      breathingTip: 'Hít bằng mũi 2 nhịp, thở ra bằng miệng 2 nhịp.',
      commonMistake: 'Ngả người ra sau quá nhiều làm giảm hiệu quả cơ bụng.',
    ),
    ExerciseItem(
      id: 'skaters',
      name: 'Bật trượt băng ngang (Skaters)',
      englishName: 'Lateral Skater Jumps',
      muscleGroup: 'Toàn thân',
      secondaryMuscles: ['Mông ngoài', 'Đùi', 'Phản xạ cổ chân'],
      defaultReps: '00:30',
      met: 7.5,
      difficulty: WorkoutIntensity.moderate,
      imageAsset: resolveMovementImage('skaters'),
      steps: [
        'Bật nhảy sang bên phải tiếp đất bằng chân phải, đưa chân trái chéo nhẹ ra sau.',
        'Đánh tay giữ thăng bằng rồi bật ngay sang trái tiếp đất bằng chân trái.',
      ],
      breathingTip: 'Thở đều theo mỗi nhịp bật sang bên.',
      commonMistake: 'Không chùng gối chân trụ khi tiếp đất.',
    ),
    ExerciseItem(
      id: 'shadow_boxing',
      name: 'Quyền anh đốt calo (Shadow Boxing)',
      englishName: 'Cardio Shadow Boxing',
      muscleGroup: 'Toàn thân',
      secondaryMuscles: ['Vai', 'Cánh tay', 'Cơ liên sườn', 'Tim mạch'],
      defaultReps: '00:45',
      met: 7.2,
      difficulty: WorkoutIntensity.moderate,
      imageAsset: resolveMovementImage('shadow_boxing'),
      steps: [
        'Đứng thế thủ chân trước chân sau, nhún nhẹ trên mũi chân.',
        'Kết hợp đấm thẳng trái – phải và móc ngang liên hoàn kèm xoay hông linh hoạt.',
      ],
      breathingTip: 'Thở ngắn dứt khoát theo từng tổ hợp đòn đấm.',
      commonMistake: 'Đứng chôn cứng hai bàn chân không di chuyển nhịp nhàng.',
    ),
    ExerciseItem(
      id: 'inchworm',
      name: 'Bò sâu đo giãn gân kheo (Inchworm)',
      englishName: 'Inchworm Walkout',
      muscleGroup: 'Toàn thân',
      secondaryMuscles: ['Vai', 'Cơ lõi', 'Đùi sau'],
      defaultReps: 'x8',
      met: 5.5,
      difficulty: WorkoutIntensity.light,
      imageAsset: resolveMovementImage('inchworm'),
      steps: [
        'Đứng thẳng, gập người chạm hai bàn tay xuống sàn trước mũi chân.',
        'Đi bộ từng bàn tay về phía trước cho tới khi vào tư thế Plank cao chuẩn.',
        'Giữ 1 giây rồi đi bộ ngược hai tay thu về sát chân và đứng thẳng dậy.',
      ],
      breathingTip: 'Hít vào khi bò tay ra Plank, thở ra khi thu người đứng lên.',
      commonMistake: 'Gập gối quá sớm làm mất tác dụng kéo giãn cơ đùi sau.',
    ),
    ExerciseItem(
      id: 'plank_jacks',
      name: 'Plank bật tách chân',
      englishName: 'Plank Jacks',
      muscleGroup: 'Toàn thân',
      secondaryMuscles: ['Bụng', 'Vai', 'Tim mạch'],
      defaultReps: '00:30',
      met: 7.8,
      difficulty: WorkoutIntensity.intense,
      imageAsset: resolveMovementImage('plank_jacks'),
      steps: [
        'Vào tư thế Plank cao với hai bàn chân khép sát nhau.',
        'Bật tách hai mũi chân rộng sang hai bên rồi bật khép lại ngay trong khi giữ lưng phẳng.',
      ],
      breathingTip: 'Thở nhịp nhàng, luôn giữ rốn hóp sát về cột sống.',
      commonMistake: 'Để hông sụp xuống mỗi nhịp bật tách chân.',
    ),

    // ── BỘ SƯU TẬP CHUYÊN SÂU CALISTHENICS & STREET WORKOUT ──────────────────
    ExerciseItem(
      id: 'diamond_pushup',
      name: 'Hít đất Kim cương (Diamond Push-Up)',
      englishName: 'Diamond Push-Up',
      muscleGroup: 'Cánh tay',
      secondaryMuscles: ['Ngực trong', 'Tay sau (Triceps)', 'Vai trước'],
      defaultReps: 'x15',
      met: 8.0,
      difficulty: WorkoutIntensity.moderate,
      imageAsset: resolveMovementImage('diamond_pushup'),
      steps: [
        'Đặt hai bàn tay sát nhau dưới ngực sao cho ngón cái và ngón trỏ chạm nhau tạo hình viên kim cương.',
        'Khép hai khuỷu tay dọc sát mạng sườn, hạ ngực chạm nhẹ mu bàn tay.',
        'Đẩy mạnh sàn khóa thẳng tay và đẩy vòm bả vai ở đỉnh.',
      ],
      breathingTip: 'Hít vào khi hạ người, thở mạnh dứt khoát khi đẩy lên.',
      commonMistake: 'Bành rộng hai khuỷu tay sang ngang làm cấn cổ tay và khuỷu.',
    ),
    ExerciseItem(
      id: 'archer_pushup',
      name: 'Hít đất Cung thủ (Archer Push-Up)',
      englishName: 'Archer Push-Up',
      muscleGroup: 'Ngực',
      secondaryMuscles: ['Vai trước', 'Tay sau', 'Cơ lõi chống xoay'],
      defaultReps: 'x12',
      met: 8.4,
      difficulty: WorkoutIntensity.intense,
      imageAsset: resolveMovementImage('archer_pushup'),
      steps: [
        'Đặt hai tay rộng gấp 1.6 lần vai, các ngón tay xoay nhẹ hướng ra ngoài.',
        'Dồn trọng tâm hạ ngực về sát bàn tay phải trong khi cánh tay trái duỗi thẳng hoàn toàn làm tay đỡ.',
        'Đẩy thẳng lên đỉnh rồi đổi bên sang tay trái.',
      ],
      breathingTip: 'Hít vào sâu khi trượt người sang bên trụ, thở ra khi đẩy về giữa.',
      commonMistake: 'Gập cả hai khuỷu tay biến động tác thành hít đất rộng tay thông thường.',
    ),
    ExerciseItem(
      id: 'pseudo_planche_pushup',
      name: 'Hít đất Nghiêng vai (Pseudo Planche Push-Up)',
      englishName: 'Pseudo Planche Push-Up',
      muscleGroup: 'Vai & Lưng',
      secondaryMuscles: ['Ngực trên', 'Gân nhị đầu', 'Cơ răng trước'],
      defaultReps: 'x10',
      met: 8.8,
      difficulty: WorkoutIntensity.intense,
      imageAsset: resolveMovementImage('pseudo_planche_pushup'),
      steps: [
        'Xoay bàn tay hướng sang hai bên hoặc chếch về phía hông, chồm mạnh hai vai vượt xa qua cổ tay.',
        'Giữ nguyên độ chồm vai phía trước suốt lúc hạ ngực sát sàn và lúc đẩy lên.',
        'Ở đỉnh động tác, mở vòm tối đa hai xương bả vai (Protraction).',
      ],
      breathingTip: 'Hít vào khi hạ, thở ra khi đẩy và giữ nguyên góc chồm vai.',
      commonMistake: 'Đẩy lùi mông về phía sau lúc lên làm mất áp lực lên vai trước.',
    ),
    ExerciseItem(
      id: 'explosive_clap_pushup',
      name: 'Hít đất Bật vỗ tay (Explosive Clap Push-Up)',
      englishName: 'Plyometric Clap Push-Up',
      muscleGroup: 'Ngực',
      secondaryMuscles: ['Tay sau', 'Sợi cơ nhanh (Fast-Twitch)'],
      defaultReps: 'x10',
      met: 8.8,
      difficulty: WorkoutIntensity.intense,
      imageAsset: resolveMovementImage('explosive_clap_pushup'),
      steps: [
        'Hạ ngực sâu tích lực đàn hồi, phát lực bùng nổ đẩy thân trên bay khỏi mặt sàn.',
        'Vỗ nhanh hai bàn tay dưới ngực rồi tiếp đất êm bằng lòng bàn tay kèm chùng nhẹ khuỷu giảm chấn.',
      ],
      breathingTip: 'Thở bật hơi mạnh ngay khoảnh khắc phóng người rời sàn.',
      commonMistake: 'Tiếp đất với khớp khuỷu khóa cứng dễ gây chấn thương cổ tay.',
    ),
    ExerciseItem(
      id: 'decline_pushup',
      name: 'Hít đất Kê cao chân (Decline Push-Up)',
      englishName: 'Decline Push-Up',
      muscleGroup: 'Ngực',
      secondaryMuscles: ['Ngực trên', 'Vai trước', 'Cơ lõi'],
      defaultReps: 'x15',
      met: 7.6,
      difficulty: WorkoutIntensity.moderate,
      imageAsset: resolveMovementImage('decline_pushup'),
      steps: [
        'Đặt hai mũi chân lên ghế/bục cao khoảng 35–45 cm, hai tay chống dưới sàn rộng bằng vai.',
        'Siết chặt bụng giữ thân người thẳng tắp, hạ ngực trên xuống sát sàn rồi đẩy lên.',
      ],
      breathingTip: 'Hít vào khi hạ xuống, thở ra khi đẩy thẳng tay.',
      commonMistake: 'Võng thắt lưng khiến áp lực dồn vào cột sống dưới.',
    ),
    ExerciseItem(
      id: 'parallel_bar_dip',
      name: 'Chống xà kép chuẩn (Parallel Bar Dips)',
      englishName: 'Parallel Bar Dips',
      muscleGroup: 'Ngực',
      secondaryMuscles: ['Tay sau', 'Vai trước'],
      defaultReps: 'x12',
      met: 8.2,
      difficulty: WorkoutIntensity.moderate,
      equipment: 'Xà kép / Ghế đôi',
      imageAsset: resolveMovementImage('parallel_bar_dip'),
      steps: [
        'Chống thẳng hai tay trên thanh xà kép, ấn vai xa tai (Scapula Depression).',
        'Hơi đổ nhẹ thân trên về trước 15°, hạ người cho đến khi khuỷu tay đạt góc vuông 90°.',
        'Đẩy dứt khoát lên vị trí khóa thẳng tay ban đầu.',
      ],
      breathingTip: 'Hít sâu mở lồng ngực khi hạ xuống, thở mạnh khi đẩy lên đỉnh.',
      commonMistake: 'Xuống quá nông hoặc đung đưa hai chân lấy đà.',
    ),
    ExerciseItem(
      id: 'straight_bar_dip',
      name: 'Chống trên xà đơn (Straight Bar Dips)',
      englishName: 'Straight Bar Dips',
      muscleGroup: 'Ngực',
      secondaryMuscles: ['Tay sau', 'Vai trước', 'Core bổ trợ Muscle-Up'],
      defaultReps: 'x10',
      met: 8.3,
      difficulty: WorkoutIntensity.intense,
      equipment: 'Xà đơn',
      imageAsset: resolveMovementImage('straight_bar_dip'),
      steps: [
        'Chống thẳng tay phía trên một thanh xà đơn ngang hông, hai chân đưa nhẹ về phía trước thanh xà.',
        'Gập khuỷu tay chồm vai về trước hạ xương ức chạm nhẹ thanh xà rồi đẩy thẳng lên.',
      ],
      breathingTip: 'Hít vào khi hạ ngực chạm xà, thở ra khi khóa thẳng khuỷu tay.',
      commonMistake: 'Để khuỷu tay choãi ngang thay vì ép hướng về sau.',
    ),
    ExerciseItem(
      id: 'australian_pullup',
      name: 'Kéo xà thấp ngang người (Australian Pull-Up)',
      englishName: 'Bodyweight Row / Australian Pull-Up',
      muscleGroup: 'Vai & Lưng',
      secondaryMuscles: ['Lưng giữa', 'Vai sau', 'Tay trước'],
      defaultReps: 'x15',
      met: 6.0,
      difficulty: WorkoutIntensity.light,
      equipment: 'Xà thấp / Cạnh bàn chắc',
      imageAsset: resolveMovementImage('australian_pullup'),
      steps: [
        'Nằm ngửa dưới thanh xà thấp, hai tay nắm rộng hơn vai, gót chân chạm đất, thân người thẳng băng.',
        'Khép hai xương bả vai và kéo lồng ngực chạm sát thanh xà, giữ 1 giây rồi hạ chậm.',
      ],
      breathingTip: 'Thở ra khi kéo ngực chạm xà, hít vào khi duỗi thẳng tay.',
      commonMistake: 'Tụt hông xuống đất làm giảm biên độ kéo của lưng giữa.',
    ),
    ExerciseItem(
      id: 'strict_pullup',
      name: 'Kéo xà đơn chuẩn (Strict Pull-Up)',
      englishName: 'Strict Overhand Pull-Up',
      muscleGroup: 'Vai & Lưng',
      secondaryMuscles: ['Cơ xô (Lats)', 'Tay trước', 'Lực nắm cẳng tay'],
      defaultReps: 'x10',
      met: 8.2,
      difficulty: WorkoutIntensity.moderate,
      equipment: 'Xà đơn',
      imageAsset: resolveMovementImage('strict_pullup'),
      steps: [
        'Treo người thẳng hết tay (Dead Hang) với lòng bàn tay hướng về trước rộng hơn vai một chút.',
        'Ghì bả vai xuống trước rồi kéo mạnh khuỷu tay về phía hông đưa cằm vượt hẳn lên trên thanh xà.',
        'Hạ người có kiểm soát 2 giây về lại Dead Hang hoàn toàn.',
      ],
      breathingTip: 'Thở ra khi kéo cằm qua xà, hít sâu khi hạ xuống.',
      commonMistake: 'Đạp giật hai chân (Kipping) hoặc không duỗi hết tay ở dưới.',
    ),
    ExerciseItem(
      id: 'chin_up',
      name: 'Kéo xà ngửa tay (Chin-Up)',
      englishName: 'Supinated Chin-Up',
      muscleGroup: 'Cánh tay',
      secondaryMuscles: ['Tay trước (Biceps)', 'Cơ xô dưới'],
      defaultReps: 'x10',
      met: 8.0,
      difficulty: WorkoutIntensity.moderate,
      equipment: 'Xà đơn',
      imageAsset: resolveMovementImage('chin_up'),
      steps: [
        'Nắm thanh xà lòng bàn tay quay vào mặt, khoảng cách rộng bằng vai.',
        'Siết cơ bụng không đung đưa, kéo ngực trên chạm thanh xà rồi hạ hết biên độ.',
      ],
      breathingTip: 'Thở ra lúc kéo lên, hít vào lúc hạ người chậm.',
      commonMistake: 'Rướn cổ ngửa cằm qua xà trong khi vai vẫn rụt cao.',
    ),
    ExerciseItem(
      id: 'archer_pullup',
      name: 'Kéo xà Cung thủ (Archer Pull-Up)',
      englishName: 'Archer Pull-Up',
      muscleGroup: 'Vai & Lưng',
      secondaryMuscles: ['Cơ xô đơn bên', 'Tay trước', 'Cẳng tay'],
      defaultReps: 'x8',
      met: 8.8,
      difficulty: WorkoutIntensity.intense,
      equipment: 'Xà đơn',
      imageAsset: resolveMovementImage('archer_pullup'),
      steps: [
        'Nắm xà rộng tay, kéo toàn bộ cơ thể lệch sang sát bàn tay phải trong khi tay trái duỗi thẳng trên xà.',
        'Hạ xuống hết cỡ rồi kéo đổi sang bên tay trái.',
      ],
      breathingTip: 'Thở mạnh khi kéo dồn sang tay chính, hít vào khi hạ về giữa.',
      commonMistake: 'Gập khuỷu của bên tay phụ trợ thay vì giữ thẳng.',
    ),
    ExerciseItem(
      id: 'explosive_chest_pullup',
      name: 'Kéo xà bùng nổ chạm ngực / bụng (High Pull-Up)',
      englishName: 'Explosive High Pull-Up',
      muscleGroup: 'Vai & Lưng',
      secondaryMuscles: ['Cơ xô', 'Tay sau dài', 'Sức mạnh bùng nổ Muscle-Up'],
      defaultReps: 'x6',
      met: 9.0,
      difficulty: WorkoutIntensity.intense,
      equipment: 'Xà đơn',
      imageAsset: resolveMovementImage('explosive_chest_pullup'),
      steps: [
        'Bắt đầu từ vị trí Hollow nhẹ phía trước mặt phẳng thanh xà.',
        'Phát lực ấn thanh xà xuống hông theo quỹ đạo vòng cung đưa xà xuống ngang xương ức hoặc rốn.',
      ],
      breathingTip: 'Nén hơi lấy áp lực ổ bụng và bật thở dứt khoát lúc kéo vụt lên.',
      commonMistake: 'Kéo sát vào mặt làm đầu bị vướng thanh xà không lên cao được.',
    ),
    ExerciseItem(
      id: 'bar_muscle_up',
      name: 'Lên xà đơn hoàn chỉnh (Bar Muscle-Up)',
      englishName: 'Clean Bar Muscle-Up',
      muscleGroup: 'Toàn thân',
      secondaryMuscles: ['Cơ xô', 'Ngực', 'Tay sau', 'Core'],
      defaultReps: 'x5',
      met: 9.5,
      difficulty: WorkoutIntensity.intense,
      equipment: 'Xà đơn cao',
      imageAsset: resolveMovementImage('bar_muscle_up'),
      steps: [
        'Phát lực kéo xà bùng nổ theo đường vòng chữ C đưa thanh xà xuống ngang bụng trên.',
        'Xoay nhanh cổ tay chồm vai qua trên thanh xà và thực hiện Straight Bar Dip đẩy khóa thẳng hai tay.',
      ],
      breathingTip: 'Thở bùng nổ ở pha kéo – chuyển tiếp và hít lại khi đã khóa tay trên đỉnh xà.',
      commonMistake: 'Lên lệch từng khuỷu tay một (Chicken-wing) dễ chấn thương khớp vai.',
    ),
    ExerciseItem(
      id: 'frog_stand',
      name: 'Thế Ếch thăng bằng tay (Frog Stand)',
      englishName: 'Frog Stand Balance',
      muscleGroup: 'Vai & Lưng',
      secondaryMuscles: ['Cổ tay', 'Vai trước', 'Cơ lõi'],
      defaultReps: '00:30',
      met: 5.8,
      difficulty: WorkoutIntensity.light,
      imageAsset: resolveMovementImage('frog_stand'),
      steps: [
        'Ngồi xổm chống hai bàn tay rộng bằng vai, tựa mặt trong hai đầu gối lên phía sau bắp tay.',
        'Chồm vai về trước và nhấc nhẹ hai bàn chân rời khỏi sàn, dùng các đầu ngón tay giữ thăng bằng.',
      ],
      breathingTip: 'Hít thở đều bằng lồng ngực, mắt nhìn điểm trên sàn cách tay 30 cm.',
      commonMistake: 'Cúi gập cằm nhìn xuống rốn làm lộn nhào về trước.',
    ),
    ExerciseItem(
      id: 'tuck_planche',
      name: 'Giữ Tuck Planche (Planche co gối)',
      englishName: 'Tuck Planche Hold',
      muscleGroup: 'Vai & Lưng',
      secondaryMuscles: ['Vai trước', 'Gân tay trước', 'Cơ răng trước'],
      defaultReps: '00:15',
      met: 8.2,
      difficulty: WorkoutIntensity.intense,
      equipment: 'Sàn / Parallettes',
      imageAsset: resolveMovementImage('tuck_planche'),
      steps: [
        'Khóa thẳng tuyệt đối hai khuỷu tay, đẩy mở vòm hai bả vai (Scapula Protraction).',
        'Chồm vai vượt trước cổ tay, rút gọn hai gối sát ngực và nâng hông cao ngang bằng vai.',
      ],
      breathingTip: 'Thở nông và giữ lực đẩy sàn liên tục không ngắt quãng.',
      commonMistake: 'Hơi chùng khuỷu tay hoặc để mông tụt thấp hơn vai.',
    ),
    ExerciseItem(
      id: 'full_planche',
      name: 'Giữ Full Planche (Thăng bằng ngang hoàn chỉnh)',
      englishName: 'Full Planche Hold',
      muscleGroup: 'Vai & Lưng',
      secondaryMuscles: ['Vai trước', 'Ngực trên', 'Mông', 'Lưng dưới'],
      defaultReps: '00:08',
      met: 9.6,
      difficulty: WorkoutIntensity.intense,
      equipment: 'Sàn / Parallettes',
      imageAsset: resolveMovementImage('full_planche'),
      steps: [
        'Từ thế chồm vai tay thẳng, nâng toàn bộ cơ thể duỗi thẳng song song mặt đất.',
        'Khóa khuỷu tay 100%, cuộn xương cụt (PPT) và khép sát hai mũi chân.',
      ],
      breathingTip: 'Giữ áp lực nội bụng căng cứng và hít thở ngắn kiểm soát.',
      commonMistake: 'Võng lưng hoặc gập hông chữ V làm lệch đường thẳng chuẩn.',
    ),
    ExerciseItem(
      id: 'tuck_front_lever',
      name: 'Giữ Tuck Front Lever (Đòn bẩy trước co gối)',
      englishName: 'Tuck Front Lever Hold',
      muscleGroup: 'Vai & Lưng',
      secondaryMuscles: ['Cơ xô', 'Vai sau', 'Cơ bụng'],
      defaultReps: '00:18',
      met: 7.8,
      difficulty: WorkoutIntensity.intense,
      equipment: 'Xà đơn',
      imageAsset: resolveMovementImage('tuck_front_lever'),
      steps: [
        'Treo trên xà với hai cánh tay khóa thẳng tuyệt đối, ấn mạnh thanh xà về phía đùi.',
        'Co hai đầu gối về phía ngực và nâng lưng nằm ngang song song mặt sàn.',
      ],
      breathingTip: 'Thở đều, luôn tưởng tượng kéo thanh xà xuống hông bằng cơ xô.',
      commonMistake: 'Co khuỷu tay hoặc ngửa cổ quá mức làm sập lưng.',
    ),
    ExerciseItem(
      id: 'full_front_lever',
      name: 'Giữ Full Front Lever (Đòn bẩy trước thẳng người)',
      englishName: 'Full Front Lever Hold',
      muscleGroup: 'Vai & Lưng',
      secondaryMuscles: ['Cơ xô', 'Core chống duỗi', 'Mông', 'Tay sau dài'],
      defaultReps: '00:10',
      met: 9.4,
      difficulty: WorkoutIntensity.intense,
      equipment: 'Xà đơn',
      imageAsset: resolveMovementImage('full_front_lever'),
      steps: [
        'Khóa thẳng khuỷu tay, siết cứng cơ xô, bụng và mông để giữ toàn bộ cơ thể nằm ngang dưới thanh xà.',
        'Vai, hông, đầu gối và cổ chân nằm trên một đường thẳng song song mặt đất.',
      ],
      breathingTip: 'Hít thở ngắn bằng mũi trong khi giữ thân cứng như thanh sắt.',
      commonMistake: 'Gãy hông xuống thấp hoặc giật đà lắc lư để ăn gian thời gian giữ.',
    ),
    ExerciseItem(
      id: 'freestanding_handstand',
      name: 'Trồng chuối thăng bằng (Handstand Hold)',
      englishName: 'Freestanding / Wall Handstand',
      muscleGroup: 'Vai & Lưng',
      secondaryMuscles: ['Vai tổng thể', 'Cổ tay', 'Cơ lõi'],
      defaultReps: '00:30',
      met: 7.5,
      difficulty: WorkoutIntensity.intense,
      imageAsset: resolveMovementImage('freestanding_handstand'),
      steps: [
        'Chống hai tay rộng bằng vai, xòe rộng các ngón tay bấu chặt sàn.',
        'Đá nhẹ chân lên trục thẳng đứng, đẩy cao bả vai che kín tai và cuộn xương cụt tránh võng lưng.',
      ],
      breathingTip: 'Hít thở êm trong khi đầu ngón tay liên tục vi chỉnh trọng tâm.',
      commonMistake: 'Ưỡn ngực võng lưng hình quả chuối do chưa đẩy hết tầm vai.',
    ),
    ExerciseItem(
      id: 'handstand_pushup',
      name: 'Chống đẩy Trồng chuối (Handstand Push-Up)',
      englishName: 'Handstand Push-Up (HSPU)',
      muscleGroup: 'Vai & Lưng',
      secondaryMuscles: ['Cơ vai', 'Tay sau', 'Ngực trên', 'Core'],
      defaultReps: 'x6',
      met: 9.2,
      difficulty: WorkoutIntensity.intense,
      imageAsset: resolveMovementImage('handstand_pushup'),
      steps: [
        'Từ thế trồng chuối dựa tường hoặc tự do, hạ đầu chéo nhẹ về phía trước hai bàn tay tạo đỉnh tam giác.',
        'Đẩy mạnh sàn đưa toàn bộ cơ thể thẳng đứng trở lại và mở hết khớp vai ở đỉnh.',
      ],
      breathingTip: 'Hít vào khi hạ người có kiểm soát, thở mạnh khi đẩy ngược lên đỉnh.',
      commonMistake: 'Hạ đầu rơi tự do đập xuống sàn không kiểm soát lực âm.',
    ),
    ExerciseItem(
      id: 'hollow_body_hold',
      name: 'Giữ bụng thuyền chuẩn Calisthenics (Hollow Body)',
      englishName: 'Hollow Body Hold',
      muscleGroup: 'Bụng',
      secondaryMuscles: ['Bụng sâu (TVA)', 'Cơ gập hông'],
      defaultReps: '00:40',
      met: 5.5,
      difficulty: WorkoutIntensity.light,
      imageAsset: resolveMovementImage('hollow_body_hold'),
      steps: [
        'Nằm ngửa, ép chặt 100% thắt lưng xuống sàn không để lọt khe hở nào.',
        'Nhấc hai bả vai rời sàn, duỗi hai chân và hai tay qua đầu tạo đường cong hình chiếc thuyền vững chắc.',
      ],
      breathingTip: 'Hít thở nông ở ngực trên trong khi rốn luôn ghì sát xuống sàn.',
      commonMistake: 'Hạ chân quá thấp khiến thắt lưng bị bật cong rời khỏi mặt sàn.',
    ),
    ExerciseItem(
      id: 'lsit_hold',
      name: 'Giữ chữ L khóa thẳng gối (L-Sit Hold)',
      englishName: 'L-Sit Isometric Hold',
      muscleGroup: 'Bụng',
      secondaryMuscles: ['Tay sau', 'Cơ gập hông', 'Đùi trước'],
      defaultReps: '00:20',
      met: 7.4,
      difficulty: WorkoutIntensity.intense,
      equipment: 'Sàn / Parallettes',
      imageAsset: resolveMovementImage('lsit_hold'),
      steps: [
        'Chống thẳng hai tay cạnh đùi, ấn mạnh bả vai xuống xa tai nhấc toàn bộ mông khỏi sàn.',
        'Duỗi thẳng cứng cả hai đầu gối và nâng hai chân tạo góc vuông 90° song song mặt đất.',
      ],
      breathingTip: 'Thở đều, siết căng đùi trước để hai gối không bị chùng.',
      commonMistake: 'Rụt vai vào cổ khiến gót chân chạm sàn ngay lập tức.',
    ),
    ExerciseItem(
      id: 'dragon_flag',
      name: 'Cờ Rồng Lý Tiểu Long (Dragon Flag)',
      englishName: 'Dragon Flag',
      muscleGroup: 'Bụng',
      secondaryMuscles: ['Toàn bộ dải bụng', 'Cơ xô', 'Lưng dưới', 'Mông'],
      defaultReps: 'x6',
      met: 8.8,
      difficulty: WorkoutIntensity.intense,
      equipment: 'Chân cột / Ghế cố định',
      imageAsset: resolveMovementImage('dragon_flag'),
      steps: [
        'Nằm ngửa hai tay nắm chặt cột/mép ghế phía sau đầu, chỉ để phần bả vai trên tựa sàn.',
        'Nâng thẳng toàn bộ cơ thể từ vai tới mũi chân lên cao rồi hạ chậm thành một đường thẳng xuống gần sàn.',
      ],
      breathingTip: 'Hít vào khi hạ chậm giữ cứng thân, thở mạnh khi kéo thân người ngược lên.',
      commonMistake: 'Gập hông chổng mông hoặc đè lực lên đốt sống cổ.',
    ),
    ExerciseItem(
      id: 'pistol_squat',
      name: 'Squat một chân (Pistol Squat)',
      englishName: 'Single-Leg Pistol Squat',
      muscleGroup: 'Chân',
      secondaryMuscles: ['Đùi trước', 'Mông', 'Khớp cổ chân', 'Cơ lõi'],
      defaultReps: 'x8 mỗi bên',
      met: 7.8,
      difficulty: WorkoutIntensity.intense,
      imageAsset: resolveMovementImage('pistol_squat'),
      steps: [
        'Đứng trụ trên một chân, chân còn lại duỗi thẳng ra phía trước song song mặt đất, hai tay vươn trước giữ thăng bằng.',
        'Hạ chậm 3 giây xuống hết biên độ (đùi sau chạm bắp chân) mà gót chân trụ không nhấc khỏi sàn, sau đó đạp đứng thẳng lên.',
      ],
      breathingTip: 'Hít vào suốt pha hạ xuống sâu, thở mạnh khi đạp gót đứng dậy.',
      commonMistake: 'Sập đầu gối chân trụ vào trong lúc đẩy lên.',
    ),
    ExerciseItem(
      id: 'wide_pullup',
      name: 'Kéo xà tay rộng (Wide Pull-Up)',
      englishName: 'Wide Grip Pull-Up',
      muscleGroup: 'Vai & Lưng',
      secondaryMuscles: ['Lưng xô rộng', 'Vai sau', 'Tay trước'],
      defaultReps: 'x10',
      met: 7.4,
      difficulty: WorkoutIntensity.moderate,
      equipment: 'Xà đơn',
      imageAsset: resolveMovementImage('wide_pullup'),
      steps: [
        'Nắm xà rộng hơn vai 1.5 lần, lòng bàn tay hướng ra ngoài.',
        'Hạ bả vai xuống, kéo ngực trên tiến sát thanh xà rồi hạ chậm.',
      ],
      breathingTip: 'Thở ra khi kéo lên qua xà, hít vào lúc hạ người xuống.',
      commonMistake: 'Mở khuỷu tay mất kiểm soát và vặn cổ khi lên đỉnh.',
    ),
    ExerciseItem(
      id: 'commando_pullup',
      name: 'Kéo xà ngang Commando',
      englishName: 'Commando Pull-Up',
      muscleGroup: 'Vai & Lưng',
      secondaryMuscles: ['Lưng xô', 'Cẳng tay', 'Cơ liên sườn'],
      defaultReps: 'x8 mỗi bên',
      met: 7.8,
      difficulty: WorkoutIntensity.intense,
      equipment: 'Xà đơn',
      imageAsset: resolveMovementImage('commando_pullup'),
      steps: [
        'Đứng dọc theo thanh xà, hai tay nắm nối tiếp trước sau sát nhau.',
        'Kéo vai chạm lần lượt bên trái rồi bên phải thanh xà.',
      ],
      breathingTip: 'Thở mạnh ở pha kéo vai chạm xà.',
      commonMistake: 'Vung chân để lấy đà xoay người.',
    ),
    ExerciseItem(
      id: 'korean_dip',
      name: 'Chống xà đơn sau lưng (Korean Dip)',
      englishName: 'Korean Dip',
      muscleGroup: 'Ngực',
      secondaryMuscles: ['Vai trước', 'Tay sau', 'Lưng trên'],
      defaultReps: 'x10',
      met: 7.5,
      difficulty: WorkoutIntensity.intense,
      equipment: 'Xà đơn thấp',
      imageAsset: resolveMovementImage('korean_dip'),
      steps: [
        'Ngồi tựa lên thanh xà với hai tay nắm phía sau mông, lòng bàn tay hướng trước hoặc sau.',
        'Nhấc hông ra trước xà, hạ sâu người rồi đẩy thẳng khuỷu tay.',
      ],
      breathingTip: 'Hít khi hạ chậm, thở ra khi đẩy khóa tay.',
      commonMistake: 'Mở khớp vai quá sâu khi chưa khởi động kỹ.',
    ),
    ExerciseItem(
      id: 'planche_lean_hold',
      name: 'Chồm vai giữ thế Planche Lean',
      englishName: 'Planche Lean Hold',
      muscleGroup: 'Ngực',
      secondaryMuscles: ['Vai trước', 'Cơ răng cưa', 'Cổ tay'],
      defaultReps: '00:25',
      met: 6.6,
      difficulty: WorkoutIntensity.moderate,
      equipment: 'Sàn / Parallettes',
      imageAsset: resolveMovementImage('planche_lean_hold'),
      steps: [
        'Vào tư thế chống đẩy tay thẳng, xoay nhẹ bàn tay ra 45°.',
        'Khóa cứng khuỷu tay, đẩy gù nhẹ bả vai (protraction) và chồm vai vượt quá cổ tay.',
      ],
      breathingTip: 'Hít thở đều, duy trì siết cơ bụng mông thẳng hàng.',
      commonMistake: 'Chùng nhẹ khuỷu tay hoặc võng thắt lưng.',
    ),
    ExerciseItem(
      id: 'tuck_planche_pushup',
      name: 'Hít đất Tuck Planche Push-Up',
      englishName: 'Tuck Planche Push-Up',
      muscleGroup: 'Ngực',
      secondaryMuscles: ['Vai trước', 'Tay sau', 'Bụng sâu'],
      defaultReps: 'x6',
      met: 8.6,
      difficulty: WorkoutIntensity.intense,
      equipment: 'Parallettes / Sàn',
      imageAsset: resolveMovementImage('tuck_planche_pushup'),
      steps: [
        'Giữ thăng bằng ở tư thế Tuck Planche trên parallettes.',
        'Chồm nhẹ vai ra trước khi gập khuỷu tay hạ vai xuống rồi đẩy thẳng tay lên lại.',
      ],
      breathingTip: 'Hít vào khi hạ vai, thở mạnh khi đẩy khóa thẳng tay.',
      commonMistake: 'Rơi chân xuống sàn khi hạ sâu.',
    ),
    ExerciseItem(
      id: 'hanging_leg_raise',
      name: 'Treo xà nâng chân chạm xà (Toes-to-Bar)',
      englishName: 'Hanging Toes-to-Bar',
      muscleGroup: 'Bụng',
      secondaryMuscles: ['Bụng dưới', 'Cơ gập hông', 'Cẳng tay'],
      defaultReps: 'x10',
      met: 6.8,
      difficulty: WorkoutIntensity.moderate,
      equipment: 'Xà đơn',
      imageAsset: resolveMovementImage('hanging_leg_raise'),
      steps: [
        'Treo thẳng người trên xà đơn, khóa bả vai ổn định.',
        'Duỗi thẳng gối và cuộn hông nâng mũi chân chạm thanh xà.',
      ],
      breathingTip: 'Thở ra hết khi kéo mũi chân lên đỉnh.',
      commonMistake: 'Lấy đà đung đưa thân sau.',
    ),
    ExerciseItem(
      id: 'windshield_wiper',
      name: 'Quạt chân trên xà (Windshield Wiper)',
      englishName: 'Hanging Windshield Wipers',
      muscleGroup: 'Bụng',
      secondaryMuscles: ['Cơ liên sườn', 'Cơ xô', 'Cơ lõi'],
      defaultReps: 'x10',
      met: 7.6,
      difficulty: WorkoutIntensity.intense,
      equipment: 'Xà đơn',
      imageAsset: resolveMovementImage('windshield_wiper'),
      steps: [
        'Treo xà nâng hai chân vuông góc lên gần thanh xà.',
        'Quét đều hai chân sang trái và sang phải như cần gạt nước.',
      ],
      breathingTip: 'Thở ra mỗi nhịp xoay hông sang hai bên.',
      commonMistake: 'Để chân rơi thấp khiến lực dồn vào thắt lưng.',
    ),
    ExerciseItem(
      id: 'bulgarian_split_squat',
      name: 'Split Squat chân sau kê cao',
      englishName: 'Bulgarian Split Squat',
      muscleGroup: 'Chân',
      secondaryMuscles: ['Đùi trước', 'Mông', 'Thăng bằng hông'],
      defaultReps: 'x12 mỗi bên',
      met: 6.6,
      difficulty: WorkoutIntensity.moderate,
      equipment: 'Ghế / Bục',
      imageAsset: resolveMovementImage('bulgarian_split_squat'),
      steps: [
        'Đặt mu bàn chân sau lên ghế thấp, chân trước bước rộng.',
        'Hạ thẳng hông xuống cho tới khi đùi trước song song sàn rồi đạp lên.',
      ],
      breathingTip: 'Hít vào khi hạ thấp gối sau, thở mạnh lúc đứng lên.',
      commonMistake: 'Gối chân trước đổ sập vào trong.',
    ),
    ExerciseItem(
      id: 'assisted_pistol_squat',
      name: 'Pistol Squat hỗ trợ',
      englishName: 'Assisted Pistol Squat',
      muscleGroup: 'Chân',
      secondaryMuscles: ['Đùi trước', 'Cổ chân', 'Mông'],
      defaultReps: 'x8 mỗi bên',
      met: 6.8,
      difficulty: WorkoutIntensity.moderate,
      equipment: 'Cột / Dây kháng lực',
      imageAsset: resolveMovementImage('assisted_pistol_squat'),
      steps: [
        'Tay giữ nhẹ cột để hỗ trợ thăng bằng, duỗi thẳng chân không trụ.',
        'Ngồi sâu hết cỡ trên chân trụ rồi đạp thẳng đứng dậy.',
      ],
      breathingTip: 'Hít khi hạ chậm, thở khi đạp đứng.',
      commonMistake: 'Dùng tay kéo quá mạnh thay vì dùng lực chân.',
    ),
    ExerciseItem(
      id: 'shrimp_squat',
      name: 'Squat Con Tôm (Shrimp Squat)',
      englishName: 'Shrimp Squat',
      muscleGroup: 'Chân',
      secondaryMuscles: ['Đùi trước', 'Mông', 'Cân bằng gối'],
      defaultReps: 'x6 mỗi bên',
      met: 8.2,
      difficulty: WorkoutIntensity.intense,
      imageAsset: resolveMovementImage('shrimp_squat'),
      steps: [
        'Đứng một chân, một tay giữ cổ chân sau gập về phía mông.',
        'Hạ người kiểm soát cho đầu gối chân sau chạm nhẹ sàn rồi đẩy lên.',
      ],
      breathingTip: 'Giữ nhịp thở ổn định, gồng bụng dưới.',
      commonMistake: 'Đập mạnh đầu gối sau xuống sàn.',
    ),
    ExerciseItem(
      id: 'front_lever_raise',
      name: 'Nâng người Front Lever Raises',
      englishName: 'Front Lever Raises',
      muscleGroup: 'Vai & Lưng',
      secondaryMuscles: ['Lưng xô', 'Bụng', 'Tay thẳng'],
      defaultReps: 'x6',
      met: 8.2,
      difficulty: WorkoutIntensity.intense,
      equipment: 'Xà đơn',
      imageAsset: resolveMovementImage('front_lever_raise'),
      steps: [
        'Treo thẳng tay trên xà đơn, khóa chặt khuỷu tay.',
        'Kéo thẳng toàn thân hoặc tư thế Tuck từ dưới lên ngang xà rồi hạ chậm.',
      ],
      breathingTip: 'Thở mạnh khi kéo thân ngang xà, hít vào lúc hạ kiểm soát.',
      commonMistake: 'Co khuỷu tay khi kéo lên.',
    ),
    ExerciseItem(
      id: 'tuck_front_lever_row',
      name: 'Kéo xà ngang Tuck Front Lever Row',
      englishName: 'Tuck Front Lever Row',
      muscleGroup: 'Vai & Lưng',
      secondaryMuscles: ['Lưng giữa', 'Cơ xô', 'Tay trước'],
      defaultReps: 'x6',
      met: 8.3,
      difficulty: WorkoutIntensity.intense,
      equipment: 'Xà đơn / Vòng treo',
      imageAsset: resolveMovementImage('tuck_front_lever_row'),
      steps: [
        'Vào tư thế giữ Tuck Front Lever nằm ngang song song sàn.',
        'Giữ hông cố định ngang vai, kéo thanh xà chạm gần hông rồi duỗi thẳng tay lại.',
      ],
      breathingTip: 'Thở ra khi kéo chạm hông.',
      commonMistake: 'Để mông tụt xuống trong lúc kéo.',
    ),
    ExerciseItem(
      id: 'front_lever_pullup',
      name: 'Front Lever Pull-Up',
      englishName: 'Front Lever Pull-Up',
      muscleGroup: 'Vai & Lưng',
      secondaryMuscles: ['Toàn bộ cơ xô', 'Vai sau', 'Bụng'],
      defaultReps: 'x4',
      met: 9.6,
      difficulty: WorkoutIntensity.intense,
      equipment: 'Xà đơn',
      imageAsset: resolveMovementImage('front_lever_pullup'),
      steps: [
        'Giữ vững Full hoặc Straddle Front Lever nằm ngang.',
        'Kéo thẳng thân người lên chạm xà và hạ xuống vẫn giữ thẳng trục ngang.',
      ],
      breathingTip: 'Nén hơi nhẹ lúc đổi chiều kéo.',
      commonMistake: 'Gãy trục hông khi kéo lên cao.',
    ),
    ExerciseItem(
      id: 'front_lever_touch',
      name: 'Front Lever Touch',
      englishName: 'Front Lever Touch',
      muscleGroup: 'Vai & Lưng',
      secondaryMuscles: ['Xô sâu', 'Vai sau', 'Bụng dưới'],
      defaultReps: '00:05',
      met: 9.8,
      difficulty: WorkoutIntensity.intense,
      equipment: 'Xà đơn',
      imageAsset: resolveMovementImage('front_lever_touch'),
      steps: [
        'Treo ở tư thế Front Lever và kéo thân cao lên cho bụng chạm sát thanh xà.',
        'Giữ tĩnh tư thế chạm xà trong 3–5 giây với thân nằm ngang.',
      ],
      breathingTip: 'Thở nông đều trong lúc siết đỉnh.',
      commonMistake: 'Gập hông hạ chân thấp hơn thanh xà.',
    ),
    ExerciseItem(
      id: 'sat_hold',
      name: 'Giữ SAT (Supinated Arm Touch)',
      englishName: 'Supinated Arm Touch (SAT)',
      muscleGroup: 'Vai & Lưng',
      secondaryMuscles: ['Nhị đầu', 'Xô dưới', 'Cơ lõi'],
      defaultReps: '00:06',
      met: 9.8,
      difficulty: WorkoutIntensity.intense,
      equipment: 'Xà đơn',
      imageAsset: resolveMovementImage('sat_hold'),
      steps: [
        'Cầm xà ngửa lòng bàn tay (Supinated) và kéo bụng chạm xà giữ thẳng thân.',
        'Khóa cứng vai và tay trước, giữ thân nằm ngang ổn định.',
      ],
      breathingTip: 'Gồng chặt vùng cơ lõi, hít thở ngắn nhịp.',
      commonMistake: 'Xoắn cổ tay hoặc không chạm nổi thân vào xà.',
    ),
    ExerciseItem(
      id: 'skin_the_cat',
      name: 'Skin the Cat & German Hang',
      englishName: 'Skin the Cat',
      muscleGroup: 'Vai & Lưng',
      secondaryMuscles: ['Khớp vai', 'Cơ xô', 'Bụng'],
      defaultReps: 'x5',
      met: 6.2,
      difficulty: WorkoutIntensity.light,
      equipment: 'Xà đơn / Vòng treo',
      imageAsset: resolveMovementImage('skin_the_cat'),
      steps: [
        'Treo thẳng tay, đưa hai chân luồn qua giữa hai tay lộn ra phía sau.',
        'Dừng 3 giây ở German Hang rồi kéo ngược người trở về vị trí ban đầu.',
      ],
      breathingTip: 'Thở chậm khi duỗi mở vai phía sau.',
      commonMistake: 'Thả rơi nhanh gây áp lực đột ngột lên gân vai.',
    ),
    ExerciseItem(
      id: 'tuck_back_lever',
      name: 'Tuck Back Lever',
      englishName: 'Tuck Back Lever',
      muscleGroup: 'Vai & Lưng',
      secondaryMuscles: ['Vai trước', 'Lưng dưới', 'Tay trước'],
      defaultReps: '00:20',
      met: 7.0,
      difficulty: WorkoutIntensity.moderate,
      equipment: 'Vòng treo / Xà đơn',
      imageAsset: resolveMovementImage('tuck_back_lever'),
      steps: [
        'Lộn người từ tư thế German Hang, khóa thẳng khuỷu tay.',
        'Thu gọn gối giữ lưng nằm ngang song song mặt sàn.',
      ],
      breathingTip: 'Thở đều, tránh nín thở lâu.',
      commonMistake: 'Mông chổng quá cao hoặc hơi gập tay.',
    ),
    ExerciseItem(
      id: 'full_back_lever',
      name: 'Full Back Lever',
      englishName: 'Full Back Lever',
      muscleGroup: 'Vai & Lưng',
      secondaryMuscles: ['Vai trước', 'Gân tay trước', 'Lưng dưới & Mông'],
      defaultReps: '00:10',
      met: 8.8,
      difficulty: WorkoutIntensity.intense,
      equipment: 'Vòng treo / Xà đơn',
      imageAsset: resolveMovementImage('full_back_lever'),
      steps: [
        'Duỗi thẳng khép hai chân nằm ngang song song sàn, khóa thẳng khuỷu tay.',
        'Siết chặt mông và đùi để thân thẳng tuyệt đối.',
      ],
      breathingTip: 'Giữ nhịp thở ổn định, mở ngực.',
      commonMistake: 'Võng thắt lưng hoặc chùng khuỷu tay.',
    ),
    ExerciseItem(
      id: 'wall_handstand_hold',
      name: 'Trồng chuối tựa tường (Chest-to-Wall)',
      englishName: 'Chest-to-Wall Handstand',
      muscleGroup: 'Vai & Lưng',
      secondaryMuscles: ['Vai trên', 'Tay sau', 'Cơ lõi'],
      defaultReps: '00:40',
      met: 6.8,
      difficulty: WorkoutIntensity.moderate,
      equipment: 'Tường',
      imageAsset: resolveMovementImage('wall_handstand_hold'),
      steps: [
        'Đi chân lùi lên tường cho bụng hướng vào tường, tay cách tường 15cm.',
        'Đẩy hết vai lên cao, siết bụng tránh ưỡn lưng.',
      ],
      breathingTip: 'Thở đều bằng mũi, mắt nhìn khoảng giữa hai tay.',
      commonMistake: 'Ưỡn cong thắt lưng kiểu chuối.',
    ),
    ExerciseItem(
      id: 'human_flag_hold',
      name: 'Cờ Người (Human Flag)',
      englishName: 'Human Flag',
      muscleGroup: 'Toàn thân',
      secondaryMuscles: ['Liên sườn', 'Vai đẩy', 'Cơ xô kéo'],
      defaultReps: '00:08',
      met: 9.2,
      difficulty: WorkoutIntensity.intense,
      equipment: 'Cột dọc / Thang xà',
      imageAsset: resolveMovementImage('human_flag_hold'),
      steps: [
        'Tay trên nắm kéo, tay dưới đẩy thẳng khóa khuỷu trên cột dọc.',
        'Nâng thẳng toàn thân nằm ngang sang một bên song song mặt sàn.',
      ],
      breathingTip: 'Gồng chắc liên sườn, thở ngắn.',
      commonMistake: 'Co khuỷu tay dưới khiến thân bị rơi xệ.',
    ),
    ExerciseItem(
      id: 'iron_cross_hold',
      name: 'Chữ Thập Vòng Treo (Iron Cross)',
      englishName: 'Iron Cross',
      muscleGroup: 'Ngực',
      secondaryMuscles: ['Xô', 'Vai', 'Gân khuỷu tay'],
      defaultReps: '00:05',
      met: 9.6,
      difficulty: WorkoutIntensity.intense,
      equipment: 'Vòng treo Gymnastic',
      imageAsset: resolveMovementImage('iron_cross_hold'),
      steps: [
        'Từ vòng treo, mở thẳng hai tay dang ngang vai tạo hình chữ thập.',
        'Ấn mạnh hai vòng xuống dưới giữ cổ tay trung tính.',
      ],
      breathingTip: 'Nén hơi ổn định lõi, thở kiểm soát.',
      commonMistake: 'Khởi động gân khuỷu tay chưa kỹ dẫn tới quá tải.',
    ),
    ExerciseItem(
      id: 'victorian_hold',
      name: 'Victorian Hold',
      englishName: 'Victorian',
      muscleGroup: 'Vai & Lưng',
      secondaryMuscles: ['Vai sau', 'Tay sau', 'Xô trên'],
      defaultReps: '00:05',
      met: 9.8,
      difficulty: WorkoutIntensity.intense,
      equipment: 'Vòng treo / Xà kép',
      imageAsset: resolveMovementImage('victorian_hold'),
      steps: [
        'Nằm ngửa trên không gian giữa hai vòng treo, ấn thẳng tay ngang thân dưới vai.',
        'Giữ toàn thân thẳng tắp nằm ngang cùng chiều với hai vòng.',
      ],
      breathingTip: 'Siết chặt vai sau và gồng bụng.',
      commonMistake: 'Đẩy hông lên cao hơn vai.',
    ),
    ExerciseItem(
      id: 'maltese_hold',
      name: 'Maltese Planche',
      englishName: 'Maltese',
      muscleGroup: 'Ngực',
      secondaryMuscles: ['Vai trước', 'Gân nhị đầu', 'Ngực'],
      defaultReps: '00:05',
      met: 9.8,
      difficulty: WorkoutIntensity.intense,
      equipment: 'Vòng treo / Sàn',
      imageAsset: resolveMovementImage('maltese_hold'),
      steps: [
        'Đặt tay rộng ngang hông trên vòng hoặc sàn, khóa thẳng khuỷu tay.',
        'Giữ toàn thân nằm ngang thấp gần sát mặt vòng.',
      ],
      breathingTip: 'Gồng chặt lõi, thở nhịp ngắn.',
      commonMistake: 'Gập khuỷu tay để giảm tải cho bắp tay trước.',
    ),
    ExerciseItem(
      id: 'one_arm_planche_hold',
      name: 'Planche Một Tay (One-Arm Planche)',
      englishName: 'One-Arm Planche',
      muscleGroup: 'Ngực',
      secondaryMuscles: ['Vai trước', 'Cổ tay', 'Liên sườn'],
      defaultReps: '00:04',
      met: 9.8,
      difficulty: WorkoutIntensity.intense,
      equipment: 'Sàn',
      imageAsset: resolveMovementImage('one_arm_planche_hold'),
      steps: [
        'Chống một tay xoay ngón tay chéo ra ngoài, tay còn lại giữ thăng bằng.',
        'Dồn trọng tâm chuẩn qua tâm bàn tay trụ và nâng thân ngang sàn.',
      ],
      breathingTip: 'Nén hơi ngắn giữ thăng bằng trục.',
      commonMistake: 'Xoắn vẹo hông quá mức.',
    ),
    ExerciseItem(
      id: 'planche_airplane_hold',
      name: 'Planche Máy Bay (Planche Airplane)',
      englishName: 'Planche Airplane',
      muscleGroup: 'Ngực',
      secondaryMuscles: ['Vai trước', 'Xô', 'Cơ lõi'],
      defaultReps: '00:05',
      met: 9.8,
      difficulty: WorkoutIntensity.intense,
      equipment: 'Vòng treo / Sàn',
      imageAsset: resolveMovementImage('planche_airplane_hold'),
      steps: [
        'Từ thế Planche mở góc tay rộng hơn vai giống đôi cánh máy bay.',
        'Khóa thẳng tay và giữ thân người nằm ngang.',
      ],
      breathingTip: 'Siết lõi đều, giữ nhịp thở nông.',
      commonMistake: 'Chùng vai khi mở góc tay rộng.',
    ),
    ExerciseItem(
      id: 'tap_swing',
      name: 'Tap Swing Lấy Đà Chuẩn',
      englishName: 'Tap Swing',
      muscleGroup: 'Vai & Lưng',
      secondaryMuscles: ['Cẳng tay', 'Cơ lõi', 'Xô'],
      defaultReps: 'x10',
      met: 6.5,
      difficulty: WorkoutIntensity.light,
      equipment: 'Xà đơn',
      imageAsset: resolveMovementImage('tap_swing'),
      steps: [
        'Treo xà thẳng tay, vung chân nhẹ về sau ở tư thế arch rồi bật hông thành hollow về trước.',
        'Giữ lực kẹp xà chắc và vai linh hoạt suốt chu kỳ văng.',
      ],
      breathingTip: 'Thở mạnh khi bật hông hướng về trước xà.',
      commonMistake: 'Co khuỷu tay sớm làm triệt tiêu biên độ văng.',
    ),
    ExerciseItem(
      id: 'swing_180',
      name: 'Swing 180 Đổi Hướng Trên Xà',
      englishName: 'Swing 180',
      muscleGroup: 'Vai & Lưng',
      secondaryMuscles: ['Cẳng tay', 'Liên sườn', 'Vai'],
      defaultReps: 'x6',
      met: 7.8,
      difficulty: WorkoutIntensity.moderate,
      equipment: 'Xà đơn',
      imageAsset: resolveMovementImage('swing_180'),
      steps: [
        'Thực hiện Tap Swing mạnh tạo đỉnh không trọng lực ở cuối pha văng trước.',
        'Nhấc hông, xoay vai 180° theo một bên và bắt lại thanh xà gọn gàng.',
      ],
      breathingTip: 'Nén hơi nhẹ lúc thả tay đổi hướng, thở ra khi bắt xà.',
      commonMistake: 'Xoay quá muộn khi cơ thể bắt đầu rơi xuống.',
    ),
    ExerciseItem(
      id: 'swing_360',
      name: 'Swing 360 Xoay Tròn Trên Không',
      englishName: 'Swing 360',
      muscleGroup: 'Toàn thân',
      secondaryMuscles: ['Vai', 'Cơ lõi', 'Cẳng tay'],
      defaultReps: 'x4',
      met: 9.0,
      difficulty: WorkoutIntensity.intense,
      equipment: 'Xà đơn',
      imageAsset: resolveMovementImage('swing_360'),
      steps: [
        'Tap Swing sâu tạo lực văng lên đỉnh cao ngang hoặc trên thanh xà.',
        'Nhấc người thẳng trục, thu tay sát thân xoay trọn 360° và bắt xà bằng hai tay.',
      ],
      breathingTip: 'Thở dứt khoát lúc hoàn tất vòng xoay bắt lại xà.',
      commonMistake: 'Giữ thân cong hoặc mở tay quá rộng làm chậm tốc độ xoay.',
    ),
    ExerciseItem(
      id: 'cali_ollie',
      name: 'Ollie / Bar Hop Trên Xà',
      englishName: 'Calisthenics Ollie',
      muscleGroup: 'Toàn thân',
      secondaryMuscles: ['Tay sau', 'Ngực', 'Bụng dưới'],
      defaultReps: 'x6',
      met: 8.2,
      difficulty: WorkoutIntensity.moderate,
      equipment: 'Xà đơn / Xà kép',
      imageAsset: resolveMovementImage('cali_ollie'),
      steps: [
        'Từ thế chống thẳng tay trên xà, đẩy hông bùng nổ bật người lên không.',
        'Thả nhanh cả hai tay khỏi thanh xà trong tích tắc rồi tiếp xà êm.',
      ],
      breathingTip: 'Thở bật lúc đẩy tay rời thanh xà.',
      commonMistake: 'Tiếp xà bằng khuỷu tay khóa cứng gây chấn động vai.',
    ),
    ExerciseItem(
      id: 'baby_giant',
      name: 'Baby Giant Quay Vòng Xà',
      englishName: 'Baby Giant',
      muscleGroup: 'Vai & Lưng',
      secondaryMuscles: ['Cẳng tay', 'Cơ lõi', 'Vai trước'],
      defaultReps: 'x5',
      met: 8.4,
      difficulty: WorkoutIntensity.intense,
      equipment: 'Xà đơn',
      imageAsset: resolveMovementImage('baby_giant'),
      steps: [
        'Từ tư thế chống thẳng tay trên xà, đẩy thân đổ sau vào vòng quay dưới xà.',
        'Tăng tốc quét chân qua đáy và kéo hông bật ngược lên đỉnh xà.',
      ],
      breathingTip: 'Hít vào ở pha hạ, thở mạnh khi kéo lên đỉnh vòng.',
      commonMistake: 'Co gối quá muộn khi đi qua điểm thấp nhất dưới xà.',
    ),
    ExerciseItem(
      id: 'giant_circle',
      name: 'Giant Swing Quay Đại Vòng 360°',
      englishName: 'Giant Swing',
      muscleGroup: 'Toàn thân',
      secondaryMuscles: ['Vai', 'Xô', 'Bụng sâu', 'Cẳng tay'],
      defaultReps: 'x4',
      met: 9.2,
      difficulty: WorkoutIntensity.intense,
      equipment: 'Xà đơn (Straps an toàn)',
      imageAsset: resolveMovementImage('giant_circle'),
      steps: [
        'Đổ thân từ tư thế Handstand trên xà thành cung tròn thẳng tay.',
        'Tap mạnh ở đáy rồi giữ thẳng thân quay tròn 360° qua đỉnh xà.',
      ],
      breathingTip: 'Điều tiết nhịp thở đều theo từng vòng quay.',
      commonMistake: 'Gập khuỷu ở điểm dưới cùng gây lực giật mạnh cổ tay.',
    ),
    ExerciseItem(
      id: 'geinger_flip',
      name: 'Geinger Lộn Ngược Bắt Xà',
      englishName: 'Geinger Release',
      muscleGroup: 'Toàn thân',
      secondaryMuscles: ['Xô', 'Vai', 'Cơ lõi', 'Cẳng tay'],
      defaultReps: 'x3',
      met: 9.5,
      difficulty: WorkoutIntensity.intense,
      equipment: 'Xà đơn (Có nệm an toàn)',
      imageAsset: resolveMovementImage('geinger_flip'),
      steps: [
        'Tap Swing tốc độ cao, quét chân vượt tầm thanh xà trước khi buông tay.',
        'Thực hiện nửa vòng salto xoay 180° quay mặt lại và bắt chặt thanh xà.',
      ],
      breathingTip: 'Giữ mắt bám vị trí thanh xà ngay khi xoay xong.',
      commonMistake: 'Thả tay khi cơ thể còn bay xa ngang thay vì bay lên cao.',
    ),
    ExerciseItem(
      id: 'tornado_360',
      name: 'Tornado 360 Xoay Kép',
      englishName: 'Tornado 360',
      muscleGroup: 'Toàn thân',
      secondaryMuscles: ['Vai', 'Liên sườn', 'Cẳng tay'],
      defaultReps: 'x3',
      met: 9.3,
      difficulty: WorkoutIntensity.intense,
      equipment: 'Xà đơn Freestyle',
      imageAsset: resolveMovementImage('tornado_360'),
      steps: [
        'Kết hợp đà Swing chéo thân với góc vai mở tạo xoắn liên hoàn trên không.',
        'Bắt lại xà ở thế thuận sau khi hoàn thành vòng xoay dứt khoát.',
      ],
      breathingTip: 'Thở gọn khi hoàn tất điểm bắt xà.',
      commonMistake: 'Mất trục hông khi chuẩn bị vào vòng xoay.',
    ),
  ];
}

/// Dịch vụ tra cứu bài tập quốc tế trực tuyến qua WGER Open Fitness API (`wger.de`).
///
/// * Tự động dịch từ khóa nhóm cơ / động tác tiếng Việt sang tiếng Anh.
/// * Lưu đệm kết quả theo từ khóa để phản hồi tức thì ở các lần tìm sau.
/// * Khi mất mạng hoặc máy chủ phản hồi chậm quá [timeout], ném
///   [ExerciseApiException] tiếng Việt rõ ràng mà không ảnh hưởng kết quả cục bộ.
class ExerciseApiService {
  ExerciseApiService({
    http.Client? client,
    this.timeout = const Duration(seconds: 10),
  }) : _client = client ?? http.Client();

  final http.Client _client;
  final Duration timeout;
  final Map<String, List<ExerciseItem>> _cache = {};

  static const Map<String, String> _viToEn = {
    'bung': 'crunch',
    'gap bung': 'crunch',
    'nguc': 'chest press',
    'chong day': 'push up',
    'hit dat': 'push up',
    'chan': 'squat',
    'dui': 'lunge',
    'mong': 'glute',
    'vai': 'shoulder raise',
    'lung': 'row',
    'xo': 'pull up',
    'tay': 'biceps curl',
    'tay truoc': 'biceps curl',
    'tay sau': 'triceps',
    'cang tay': 'wrist curl',
    'toan than': 'burpee',
    'dot mo': 'jumping',
    'cardio': 'high knees',
    'gian co': 'stretch',
    'yoga': 'plank',
  };

  String _translateQuery(String raw) {
    final norm = WorkoutCalculator.normalizeVietnamese(raw);
    for (final entry in _viToEn.entries) {
      if (norm == entry.key || norm.contains(entry.key)) {
        return entry.value;
      }
    }
    return raw.trim();
  }

  String _mapCategoryToVietnamese(String rawCategory) {
    final lower = rawCategory.toLowerCase();
    if (lower.contains('abs') || lower.contains('calves') == false && lower.contains('core')) {
      return 'Bụng';
    }
    if (lower.contains('chest')) return 'Ngực';
    if (lower.contains('arm') || lower.contains('bicep') || lower.contains('tricep')) {
      return 'Cánh tay';
    }
    if (lower.contains('leg') || lower.contains('calf') || lower.contains('calves')) {
      return 'Chân';
    }
    if (lower.contains('glute')) return 'Mông';
    if (lower.contains('shoulder') || lower.contains('back')) {
      return 'Vai & Lưng';
    }
    if (lower.contains('cardio')) return 'Toàn thân';
    return 'Toàn thân';
  }

  Future<List<ExerciseItem>> searchOnline(String keyword) async {
    final cleaned = keyword.trim();
    if (cleaned.length < 2) return const [];

    final cacheKey = WorkoutCalculator.normalizeVietnamese(cleaned);
    final cached = _cache[cacheKey];
    if (cached != null) return cached;

    final term = _translateQuery(cleaned);
    final uri = Uri.https('wger.de', '/api/v2/exercise/search/', {
      'language': '2',
      'term': term,
    });

    http.Response response;
    try {
      response = await _client
          .get(uri, headers: const {'Accept': 'application/json'})
          .timeout(timeout);
    } on TimeoutException {
      throw const ExerciseApiException(
        'Hết thời gian kết nối máy chủ bài tập quốc tế. Vẫn hiển thị thư viện ngoại tuyến.',
      );
    } catch (_) {
      throw const ExerciseApiException(
        'Không có kết nối mạng để tra cứu trực tuyến. Vẫn hiển thị thư viện ngoại tuyến.',
      );
    }

    if (response.statusCode != 200) {
      throw ExerciseApiException(
        'Dịch vụ bài tập quốc tế tạm bận (mã ${response.statusCode}).',
      );
    }

    try {
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      final suggestions = (decoded is Map ? decoded['suggestions'] : null);
      if (suggestions is! List) return const [];

      final items = <ExerciseItem>[];
      final seen = <String>{};
      for (final raw in suggestions.take(15)) {
        if (raw is! Map) continue;
        final data = raw['data'];
        final map = data is Map ? data : raw;
        final name = (map['name'] ?? raw['value'])?.toString().trim() ?? '';
        if (name.isEmpty || !seen.add(name.toLowerCase())) continue;

        final catRaw = map['category']?.toString() ?? '';
        final vnMuscle = _mapCategoryToVietnamese(catRaw);
        final id = 'wger-${map['id'] ?? name.hashCode.abs()}';

        items.add(
          ExerciseItem(
            id: id,
            name: name,
            englishName: name,
            muscleGroup: vnMuscle,
            secondaryMuscles: catRaw.isNotEmpty ? [catRaw] : const [],
            defaultReps: 'x12',
            met: 5.8,
            difficulty: WorkoutIntensity.moderate,
            equipment: ' Linh hoạt / Gym',
            imageAsset:
                resolveMuscleLevelImage(vnMuscle, WorkoutIntensity.moderate),
            steps: [
              'Khởi động kỹ khớp liên quan tới nhóm cơ $vnMuscle trước khi thực hiện "$name".',
              'Giữ cột sống trung tính, thực hiện lượt phát lực dứt khoát và lượt hạ chậm 2 giây.',
              'Duy trì 3 hiệp x 12 lần lặp, nghỉ 30–45 giây giữa các hiệp.',
            ],
            breathingTip:
                'Thở ra ở pha dùng lực chính và hít vào sâu ở pha trả về vị trí ban đầu.',
            commonMistake:
                'Dùng quán tính giật người thay vì kiểm soát biên độ co giãn cơ.',
            source: 'wger',
          ),
        );
      }

      _cache[cacheKey] = items;
      return items;
    } catch (_) {
      throw const ExerciseApiException(
        'Không đọc được dữ liệu từ thư viện bài tập quốc tế.',
      );
    }
  }
}
