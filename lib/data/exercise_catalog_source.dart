import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/workout.dart';
import '../utils/workout_calculator.dart';

/// Ngoại lệ có thông báo tiếng Việt khi tra cứu bài tập trực tuyến thất bại.
class ExerciseApiException implements Exception {
  const ExerciseApiException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// Ánh xạ tên ảnh động tác sang file có thực trong `assets/images/exercise/`.
String resolveMovementImage(String slug) {
  const available = <String>{
    'abs_crunch',
    'arm_circles',
    'arm_curls',
    'heel_touches',
    'knee_pushups',
    'leg_raises',
    'mountain_climbers',
    'plank',
    'reverse_flys',
    'russian_twist',
    'shoulder_taps',
    'straight_punches',
    'triceps_dips',
    'triceps_extensions',
    'wall_pushups',
    'wrist_curls',
    'wrist_extensions',
  };
  const aliases = <String, String>{
    'wall_pushups_chest': 'wall_pushups',
    'pike_pushups': 'triceps_dips',
    'lateral_raises': 'reverse_flys',
    'y_raises': 'reverse_flys',
    'plank_shoulder_taps': 'shoulder_taps',
    'pushups': 'knee_pushups',
    'wide_pushups': 'knee_pushups',
    'incline_pushups': 'wall_pushups',
    'up_down_plank': 'plank',
    'standing_chest_squeeze': 'arm_curls',
    'arm_scissors': 'arm_circles',
    'squat': 'leg_raises',
    'lunges': 'mountain_climbers',
    'jumping_jacks': 'arm_circles',
    'calf_raises': 'heel_touches',
    'wall_sit': 'plank',
    'jump_squats': 'mountain_climbers',
    'glute_bridge': 'heel_touches',
    'donkey_kicks': 'leg_raises',
    'clamshell': 'russian_twist',
    'single_leg_glute_bridge': 'leg_raises',
    'fire_hydrants': 'mountain_climbers',
    'sumo_squat': 'heel_touches',
    'superman': 'plank',
    'bird_dog': 'plank',
    'childs_pose': 'plank',
    'opposite_arm_leg_raise': 'shoulder_taps',
    'cobra_stretch': 'plank',
    'front_raises': 'straight_punches',
    'good_morning': 'reverse_flys',
    'burpees': 'mountain_climbers',
    'high_knees': 'mountain_climbers',
    'skaters': 'russian_twist',
    'shadow_boxing': 'straight_punches',
  };
  final resolved = aliases[slug] ?? (available.contains(slug) ? slug : null);
  if (resolved == null) {
    return 'assets/images/exercise/workout_hero_bg.png';
  }
  return 'assets/images/exercise/exercise_$resolved.png';
}

/// Ánh xạ ảnh banner nhóm cơ theo cấp độ trong `assets/images/exercise/`.
String resolveMuscleLevelImage(String muscle, WorkoutIntensity intensity) {
  final slug = switch (muscle) {
    'Bụng' => 'abs',
    'Cánh tay' => 'arm',
    'Cẳng tay' => 'forearm',
    'Ngực' => 'chest',
    'Chân' => 'leg',
    'Mông' => 'glutes',
    'Vai & Lưng' => 'shoulders_back',
    _ => 'abs',
  };
  final level = switch (intensity) {
    WorkoutIntensity.light => 'beginner',
    WorkoutIntensity.moderate => 'intermediate',
    WorkoutIntensity.intense => 'advanced',
  };
  return 'assets/images/exercise/muscle_${slug}_$level.png';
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
    final items =
        _builtInExercises.where((e) => e.muscleGroup == muscleGroup).toList();
    return items.isNotEmpty
        ? items
        : _builtInExercises.where((e) => e.muscleGroup == 'Bụng').toList();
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
      imageAsset: resolveMovementImage('plank'),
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
      imageAsset: resolveMovementImage('mountain_climbers'),
      steps: [
        'Vào tư thế Plank cao với hai bàn chân khép sát nhau.',
        'Bật tách hai mũi chân rộng sang hai bên rồi bật khép lại ngay trong khi giữ lưng phẳng.',
      ],
      breathingTip: 'Thở nhịp nhàng, luôn giữ rốn hóp sát về cột sống.',
      commonMistake: 'Để hông sụp xuống mỗi nhịp bật tách chân.',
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
