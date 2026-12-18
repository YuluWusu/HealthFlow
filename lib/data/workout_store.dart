import '../models/workout.dart';

/// Giao diện đồng bộ đám mây của module Tập luyện.
abstract class WorkoutSyncable {
  bool get canSync;

  Future<bool> syncUp(String userId);

  Future<int> syncDown(String userId);
}

/// Lớp lưu trữ bài tập: danh mục gợi ý, nhật ký buổi tập, chương trình tự tạo
/// và cài đặt mục tiêu cá nhân.
abstract class WorkoutStore {
  Future<List<Workout>> catalog();

  Future<Workout?> findWorkout(String workoutId);

  Future<List<WorkoutLog>> logsByDay(String userId, DateTime day);

  Future<List<WorkoutLog>> logsByUser(String userId);

  Future<List<WorkoutLog>> logsInRange(
    String userId,
    DateTime from,
    DateTime to,
  );

  Future<void> insertLog(WorkoutLog log);

  Future<void> updateLog(WorkoutLog log);

  Future<void> deleteLog(String logId);

  Future<List<CustomWorkoutPlan>> customPlans(String userId);

  Future<void> saveCustomPlan(CustomWorkoutPlan plan);

  Future<void> deleteCustomPlan(String planId);

  Future<String?> getSetting(String userId, String key);

  Future<void> setSetting(String userId, String key, String value);

  Future<void> seedIfEmpty(String userId);
}

class InMemoryWorkoutStore implements WorkoutStore {
  final List<Workout> _catalog = seedCatalog();
  final List<WorkoutLog> _logs = [];
  final List<CustomWorkoutPlan> _plans = [];
  final Map<String, String> _settings = {};

  @override
  Future<List<Workout>> catalog() async => List.unmodifiable(_catalog);

  @override
  Future<Workout?> findWorkout(String workoutId) async {
    for (final workout in _catalog) {
      if (workout.id == workoutId) return workout;
    }
    return null;
  }

  @override
  Future<List<WorkoutLog>> logsByDay(String userId, DateTime day) async {
    final result = _logs.where((log) {
      return log.userId == userId &&
          log.completedAt.year == day.year &&
          log.completedAt.month == day.month &&
          log.completedAt.day == day.day;
    }).toList()
      ..sort((a, b) => b.completedAt.compareTo(a.completedAt));
    return result;
  }

  @override
  Future<List<WorkoutLog>> logsByUser(String userId) async {
    final result = _logs.where((l) => l.userId == userId).toList()
      ..sort((a, b) => b.completedAt.compareTo(a.completedAt));
    return result;
  }

  @override
  Future<List<WorkoutLog>> logsInRange(
    String userId,
    DateTime from,
    DateTime to,
  ) async {
    final start = DateTime(from.year, from.month, from.day);
    final endExclusive = DateTime(to.year, to.month, to.day + 1);
    final result = _logs.where((l) {
      return l.userId == userId &&
          !l.completedAt.isBefore(start) &&
          l.completedAt.isBefore(endExclusive);
    }).toList()
      ..sort((a, b) => b.completedAt.compareTo(a.completedAt));
    return result;
  }

  @override
  Future<void> insertLog(WorkoutLog log) async {
    _logs.removeWhere((e) => e.id == log.id);
    _logs.add(log);
  }

  @override
  Future<void> updateLog(WorkoutLog log) async {
    final index = _logs.indexWhere((e) => e.id == log.id);
    if (index >= 0) {
      _logs[index] = log;
    } else {
      _logs.add(log);
    }
  }

  @override
  Future<void> deleteLog(String logId) async {
    _logs.removeWhere((e) => e.id == logId);
  }

  @override
  Future<List<CustomWorkoutPlan>> customPlans(String userId) async {
    final result = _plans.where((p) => p.userId == userId).toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return result;
  }

  @override
  Future<void> saveCustomPlan(CustomWorkoutPlan plan) async {
    final index = _plans.indexWhere((p) => p.id == plan.id);
    if (index >= 0) {
      _plans[index] = plan;
    } else {
      _plans.add(plan);
    }
  }

  @override
  Future<void> deleteCustomPlan(String planId) async {
    _plans.removeWhere((p) => p.id == planId);
  }

  @override
  Future<String?> getSetting(String userId, String key) async {
    return _settings['$userId::$key'];
  }

  @override
  Future<void> setSetting(String userId, String key, String value) async {
    _settings['$userId::$key'] = value;
  }

  @override
  Future<void> seedIfEmpty(String userId) async {
    final hasLogs = _logs.any((l) => l.userId == userId);
    if (!hasLogs) {
      _logs.addAll(seedLogsFor(userId));
    }
    final hasPlans = _plans.any((p) => p.userId == userId);
    if (!hasPlans) {
      _plans.addAll(seedPlansFor(userId));
    }
  }

  /// Dữ liệu nhật ký mẫu cho tài khoản demo để trình diễn biểu đồ và chuỗi ngày.
  static List<WorkoutLog> seedLogsFor(String userId, {DateTime? now}) {
    final ref = now ?? DateTime.now();
    final today = DateTime(ref.year, ref.month, ref.day, 7, 30);
    return [
      WorkoutLog(
        id: 'seed-wk-$userId-1',
        userId: userId,
        workoutId: 'Bụng_beginner',
        workoutName: 'Bụng Người bắt đầu',
        minutes: 16,
        caloriesBurned: 95,
        completedAt: today.subtract(const Duration(days: 3)),
        durationSeconds: 16 * 60,
        category: 'Bụng',
        intensity: WorkoutIntensity.light,
        exercisesCompleted: 4,
        feedback: WorkoutFeedback.justRight,
        note: 'Khởi động buổi sáng sảng khoái',
      ),
      WorkoutLog(
        id: 'seed-wk-$userId-2',
        userId: userId,
        workoutId: 'workout-di-bo-nhanh',
        workoutName: 'Đi bộ nhanh',
        minutes: 25,
        caloriesBurned: 150,
        completedAt: today.subtract(const Duration(days: 2)),
        durationSeconds: 25 * 60,
        category: 'Tim mạch',
        intensity: WorkoutIntensity.moderate,
        exercisesCompleted: 1,
        feedback: WorkoutFeedback.justRight,
        note: 'Đi bộ quanh công viên',
      ),
      WorkoutLog(
        id: 'seed-wk-$userId-3',
        userId: userId,
        workoutId: 'Cánh tay_intermediate',
        workoutName: 'Cánh tay Trung bình',
        minutes: 25,
        caloriesBurned: 160,
        completedAt: today.subtract(const Duration(days: 1)),
        durationSeconds: 25 * 60,
        category: 'Cánh tay',
        intensity: WorkoutIntensity.moderate,
        exercisesCompleted: 5,
        feedback: WorkoutFeedback.justRight,
        note: 'Cơ tay săn chắc hơn',
      ),
    ];
  }

  /// Chương trình tùy chỉnh mẫu khởi tạo sẵn cho người dùng mới / demo.
  static List<CustomWorkoutPlan> seedPlansFor(String userId, {DateTime? now}) {
    final ref = now ?? DateTime.now();
    return [
      CustomWorkoutPlan(
        id: 'seed-plan-$userId-morning',
        userId: userId,
        name: 'Khởi động buổi sáng 10 phút',
        description: 'Đánh thức cơ bụng và vai lưng nhẹ nhàng tại nhà',
        category: 'Toàn thân',
        intensity: WorkoutIntensity.light,
        restSeconds: 25,
        createdAt: ref,
        exercises: [
          ConfiguredExercise(
            exerciseId: 'arm_circles',
            name: 'Xoay tay khởi động',
            reps: '00:30',
            imageAsset: resolveMovementImage('arm_circles'),
            muscleGroup: 'Vai & Lưng',
            met: 3.5,
          ),
          ConfiguredExercise(
            exerciseId: 'abs_crunch',
            name: 'Gập bụng cơ bản',
            reps: 'x15',
            imageAsset: resolveMovementImage('abs_crunch'),
            muscleGroup: 'Bụng',
            met: 4.5,
          ),
          ConfiguredExercise(
            exerciseId: 'plank',
            name: 'Plank siết cơ lõi',
            reps: '00:30',
            imageAsset: resolveMovementImage('plank'),
            muscleGroup: 'Bụng',
            met: 4.8,
          ),
          ConfiguredExercise(
            exerciseId: 'wall_pushups',
            name: 'Chống đẩy vào tường',
            reps: 'x15',
            imageAsset: resolveMovementImage('wall_pushups'),
            muscleGroup: 'Cánh tay',
            met: 4.0,
          ),
        ],
      ),
    ];
  }

  /// Danh sách bài tập sức bền & vận động gợi ý tiêu chuẩn.
  static List<Workout> seedCatalog() {
    return [
      Workout(
        id: 'workout-suc-ben-push-pull',
        name: 'Hít đất & Kéo xà sức bền',
        durationMinutes: 25,
        caloriesBurned: 220,
        intensity: WorkoutIntensity.moderate,
        category: 'Sức bền',
        met: 7.2,
        exerciseCount: 5,
        description: 'Kết hợp hít đất, kéo xà và chống xà tăng sức bền thân trên.',
        imageAsset: resolveMovementImage('strict_pullup'),
      ),
      Workout(
        id: 'workout-cardio-nhe',
        name: 'Cardio nhẹ',
        durationMinutes: 20,
        caloriesBurned: 180,
        intensity: WorkoutIntensity.light,
        category: 'Đốt mỡ',
        met: 5.0,
        exerciseCount: 5,
        description: 'Tăng nhịp tim vừa phải, đốt mỡ toàn thân không cần dụng cụ.',
        imageAsset: resolveMovementImage('high_knees'),
      ),
      Workout(
        id: 'workout-tap-suc-manh',
        name: 'Tập sức mạnh toàn thân',
        durationMinutes: 30,
        caloriesBurned: 260,
        intensity: WorkoutIntensity.intense,
        category: 'Tăng cơ',
        met: 7.5,
        exerciseCount: 6,
        description: 'Hít đất, kéo xà, gập bụng và squat phát triển cơ đều đặn.',
        imageAsset: resolveMovementImage('pushups'),
      ),
      Workout(
        id: 'workout-hiit-dot-mo',
        name: 'HIIT Đốt mỡ cấp tốc',
        durationMinutes: 18,
        caloriesBurned: 220,
        intensity: WorkoutIntensity.intense,
        category: 'Đốt mỡ',
        met: 9.0,
        exerciseCount: 6,
        description: 'Tập ngắt quãng cường độ cao giúp tiêu hao năng lượng nhanh.',
        imageAsset: resolveMovementImage('burpees'),
      ),
      Workout(
        id: 'workout-yoga',
        name: 'Yoga & Mở khớp',
        durationMinutes: 15,
        caloriesBurned: 90,
        intensity: WorkoutIntensity.light,
        category: 'Thư giãn',
        met: 3.2,
        exerciseCount: 4,
        description: 'Mở khớp vai, cổ tay và giải tỏa căng cơ sau buổi tập.',
        imageAsset: resolveMovementImage('bird_dog'),
      ),
      Workout(
        id: 'workout-di-bo-nhanh',
        name: 'Đi bộ nhanh',
        durationMinutes: 25,
        caloriesBurned: 150,
        intensity: WorkoutIntensity.moderate,
        category: 'Tim mạch',
        met: 4.5,
        exerciseCount: 1,
        description: 'Vận động tim mạch bền bỉ ngoài trời hoặc trên máy.',
        imageAsset: resolveMuscleLevelImage('Chân', WorkoutIntensity.moderate),
      ),
      Workout(
        id: 'workout-gian-co',
        name: 'Giãn cơ toàn thân',
        durationMinutes: 10,
        caloriesBurned: 60,
        intensity: WorkoutIntensity.light,
        category: 'Thư giãn',
        met: 2.8,
        exerciseCount: 4,
        description: 'Thư giãn khớp và phục hồi cơ bắp sau ngày dài.',
        imageAsset: resolveMovementImage('inchworm'),
      ),
      Workout(
        id: 'workout-chay-bo',
        name: 'Chạy bộ ngoài trời',
        durationMinutes: 30,
        caloriesBurned: 290,
        intensity: WorkoutIntensity.intense,
        category: 'Tim mạch',
        met: 8.5,
        exerciseCount: 1,
        description: 'Đốt calo tốc độ cao và tăng sức bền tim phổi.',
        imageAsset: resolveMovementImage('skaters'),
      ),
    ];
  }
}
