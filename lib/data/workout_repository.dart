import 'package:flutter/foundation.dart';

import '../models/calisthenics_models.dart';
import '../models/workout.dart';
import '../utils/workout_calculator.dart';
import 'calisthenics_catalog.dart';
import 'exercise_catalog_source.dart';
import 'leverage_progression_graph.dart';
import 'synced_workout_store.dart';
import 'workout_store.dart';

/// Trung tâm trạng thái và nghiệp vụ của module Tập luyện.
///
/// Quản lý danh mục gợi ý, kho 52+ động tác chuẩn (kèm tra cứu trực tuyến WGER),
/// nhật ký buổi tập theo ngày & toàn kỳ, chương trình tự tạo (`CustomWorkoutPlan`),
/// cài đặt mục tiêu tuần/ngày, chuỗi ngày liên tiếp (Streak), huy hiệu thành tích
/// và đồng bộ hai chiều SQLite ↔ Cloud Firestore.
class WorkoutRepository extends ChangeNotifier {
  WorkoutRepository({
    WorkoutStore? store,
    ExerciseApiService? apiService,
  })  : _store = store ?? InMemoryWorkoutStore(),
        _apiService = apiService ?? ExerciseApiService();

  static const String keyGoalSettings = 'goal_settings_v1';
  static const String keyCalisthenicsRecords = 'calisthenics_records_v1';

  /// Mã định danh tăng đơn điệu tránh trùng khi ghi nhiều bản ghi trong cùng microsecond.
  static int _idSequence = 0;

  static String _nextId(String prefix) {
    _idSequence++;
    return '$prefix-${DateTime.now().microsecondsSinceEpoch}-$_idSequence';
  }

  /// Mục tiêu số phút tập mặc định mỗi ngày (giữ hằng số cho Dashboard).
  static const int dailyMinuteGoal = 60;

  final WorkoutStore _store;
  final ExerciseApiService _apiService;

  /// Đi qua `Object` vì `WorkoutStore` và `WorkoutSyncable` là hai interface độc lập.
  WorkoutSyncable? get _syncable {
    final Object store = _store;
    return store is WorkoutSyncable ? store : null;
  }

  String? _activeUserId;
  DateTime _selectedDay = DateTime.now();

  List<Workout> _catalog = const [];
  List<WorkoutLog> _todayLogs = const [];
  List<WorkoutLog> _allLogs = const [];
  List<CustomWorkoutPlan> _customPlans = const [];
  WorkoutGoalSettings _goalSettings = const WorkoutGoalSettings();
  CalisthenicsRecords _calisthenicsRecords = const CalisthenicsRecords();

  List<Workout> get catalog => _catalog;
  List<WorkoutLog> get todayLogs => _todayLogs;
  List<WorkoutLog> get allLogs => _allLogs;
  List<CustomWorkoutPlan> get customPlans => _customPlans;
  WorkoutGoalSettings get goalSettings => _goalSettings;
  CalisthenicsRecords get calisthenicsRecords => _calisthenicsRecords;
  DateTime get selectedDay => _selectedDay;

  StreetWorkoutRank get streetRank =>
      _calisthenicsRecords.computeRank(completedSessions: _allLogs.length);

  List<ExerciseItem> get exerciseCatalog => ExerciseCatalogSource.instance.all;

  /// Tổng số phút đã tập hôm nay.
  int get minutesToday =>
      _todayLogs.fold(0, (sum, log) => sum + log.minutes);

  /// Tổng năng lượng đã đốt hôm nay.
  int get caloriesBurnedToday =>
      _todayLogs.fold(0, (sum, log) => sum + log.caloriesBurned);

  /// Mục tiêu số phút cá nhân hóa của người dùng (mặc định 60 phút).
  int get effectiveDailyMinuteGoal => _goalSettings.dailyMinuteGoal;

  /// Tỉ lệ hoàn thành mục tiêu tập luyện hôm nay, giới hạn trong khoảng 0..1.
  double get goalProgress =>
      (minutesToday / effectiveDailyMinuteGoal).clamp(0.0, 1.0);

  int get goalPercent => (goalProgress * 100).round();

  /// Tổng số buổi tập đã lưu của người dùng.
  int get totalSessions => _allLogs.length;

  /// Tổng năng lượng đã đốt từ trước đến nay.
  int get totalCaloriesBurned =>
      _allLogs.fold(0, (sum, log) => sum + log.caloriesBurned);

  /// Tổng số phút vận động từ trước đến nay.
  int get totalMinutesTrained =>
      _allLogs.fold(0, (sum, log) => sum + log.minutes);

  /// Thông tin chuỗi ngày tập liên tiếp (Streak) và lịch điểm danh tuần thực tế.
  WorkoutStreakInfo get streakInfo => WorkoutCalculator.computeStreak(
        _allLogs,
        weeklyDaysGoal: _goalSettings.weeklyDaysGoal,
        firstDayOfWeek: _goalSettings.firstDayOfWeek,
      );

  /// Huy hiệu thành tích mở khóa của người dùng.
  WorkoutAchievements get achievements => WorkoutCalculator.computeAchievements(
        allLogs: _allLogs,
        customPlanCount: _customPlans.length,
      );

  /// Kiểm tra một chương trình / bài tập đã được tập hôm nay chưa.
  bool isCompletedToday(String workoutId) =>
      _todayLogs.any((l) => l.workoutId == workoutId);

  // ── Nạp dữ liệu ────────────────────────────────────────────────────────────

  Future<void> loadCatalog() async {
    _catalog = await _store.catalog();
    notifyListeners();
  }

  /// Nạp toàn diện dữ liệu tập luyện của [userId] (cài đặt, chương trình tùy chỉnh,
  /// toàn bộ lịch sử & ngày hôm nay), kèm khôi phục nền từ Cloud nếu đăng nhập máy mới.
  Future<void> loadForUser(
    String userId, {
    bool seedIfEmpty = false,
  }) async {
    _activeUserId = userId;
    if (seedIfEmpty) {
      await _store.seedIfEmpty(userId);
    } else if (_store is SyncedWorkoutStore) {
      await _store.seedStarterPlanIfEmpty(userId);
    }

    final rawGoal = await _store.getSetting(userId, keyGoalSettings);
    _goalSettings = WorkoutGoalSettings.decode(rawGoal);
    final rawCali = await _store.getSetting(userId, keyCalisthenicsRecords);
    _calisthenicsRecords = CalisthenicsRecords.decode(rawCali);
    _customPlans = await _store.customPlans(userId);
    await loadDay(userId);

    // Kéo đồng bộ nền từ Cloud Firestore (nếu có phiên Firebase) rồi làm mới.
    final syncable = _syncable;
    if (syncable != null && syncable.canSync) {
      syncable.syncDown(userId).then((changed) async {
        if (changed > 0 && _activeUserId == userId) {
          final updatedGoal = await _store.getSetting(userId, keyGoalSettings);
          _goalSettings = WorkoutGoalSettings.decode(updatedGoal);
          final updatedCali =
              await _store.getSetting(userId, keyCalisthenicsRecords);
          _calisthenicsRecords = CalisthenicsRecords.decode(updatedCali);
          _customPlans = await _store.customPlans(userId);
          await loadDay(userId);
        }
      }).catchError((Object _) {});
    }
  }

  Future<void> loadDay(String userId, {DateTime? day}) async {
    _activeUserId = userId;
    final targetDay = day ?? DateTime.now();
    _selectedDay = targetDay;
    _todayLogs = await _store.logsByDay(userId, DateTime.now());
    _allLogs = await _store.logsByUser(userId);
    final rawGoal = await _store.getSetting(userId, keyGoalSettings);
    if (rawGoal != null) {
      _goalSettings = WorkoutGoalSettings.decode(rawGoal);
    }
    final rawCali = await _store.getSetting(userId, keyCalisthenicsRecords);
    if (rawCali != null) {
      _calisthenicsRecords = CalisthenicsRecords.decode(rawCali);
    }
    _customPlans = await _store.customPlans(userId);
    notifyListeners();
  }

  Future<List<WorkoutLog>> logsInRange(
    String userId,
    DateTime from,
    DateTime to,
  ) {
    return _store.logsInRange(userId, from, to);
  }

  WorkoutPeriodSummary summarizePeriod({
    required DateTime from,
    required DateTime to,
  }) {
    return WorkoutCalculator.summarizePeriod(
      _allLogs,
      from: from,
      to: to,
      weeklyDaysGoal: _goalSettings.weeklyDaysGoal,
    );
  }

  // ── Ghi nhận, Sửa, Xóa & Hoàn tác buổi tập ─────────────────────────────────

  /// Ghi nhận một buổi tập đã hoàn thành (hỗ trợ cả tính kcal theo thời gian thực
  /// & cân nặng người dùng theo chuẩn ACSM).
  Future<WorkoutLog> completeWorkout({
    required String userId,
    required Workout workout,
    int? actualSeconds,
    double? userWeightKg,
    int? overrideCalories,
    int? exercisesCompleted,
    WorkoutFeedback feedback = WorkoutFeedback.none,
    String note = '',
    DateTime? completedAt,
  }) async {
    final log = WorkoutLog.fromWorkout(
      id: _nextId('log'),
      userId: userId,
      workout: workout,
      completedAt: completedAt ?? DateTime.now(),
      actualSeconds: actualSeconds,
      userWeightKg: userWeightKg,
      overrideCalories: overrideCalories,
      exercisesCompleted: exercisesCompleted,
      feedback: feedback,
      note: note,
    );
    await _store.insertLog(log);
    await loadDay(userId);
    return log;
  }

  /// Ghi nhanh một buổi vận động ngoài trời / thể thao / tự tập.
  Future<WorkoutLog> addManualLog({
    required String userId,
    required String workoutName,
    required String category,
    required int minutes,
    required WorkoutIntensity intensity,
    double? userWeightKg,
    int? customCalories,
    DateTime? completedAt,
    WorkoutFeedback feedback = WorkoutFeedback.justRight,
    String note = '',
  }) async {
    final safeMins = minutes.clamp(1, 600);
    final kcal = (customCalories != null && customCalories > 0)
        ? customCalories
        : WorkoutCalculator.estimateCalories(
            met: intensity.met,
            weightKg: (userWeightKg != null && userWeightKg > 0)
                ? userWeightKg
                : 60.0,
            durationSeconds: safeMins * 60,
          );

    final log = WorkoutLog(
      id: _nextId('log'),
      userId: userId,
      workoutId: 'manual-${WorkoutCalculator.normalizeVietnamese(workoutName).replaceAll(' ', '-')}',
      workoutName: workoutName.trim(),
      minutes: safeMins,
      caloriesBurned: kcal,
      completedAt: completedAt ?? DateTime.now(),
      durationSeconds: safeMins * 60,
      category: category,
      intensity: intensity,
      exercisesCompleted: 1,
      feedback: feedback,
      note: note.trim(),
    );
    await _store.insertLog(log);
    await loadDay(userId);
    return log;
  }

  /// Cập nhật một bản ghi buổi tập (ví dụ cập nhật feedback / ghi chú / thời lượng).
  Future<void> updateLog(WorkoutLog log) async {
    await _store.updateLog(log);
    await loadDay(log.userId);
  }

  /// Xóa một buổi tập và trả về bản ghi vừa xóa để giao diện hỗ trợ nút "Hoàn tác".
  Future<WorkoutLog?> deleteLog(String userId, String logId) async {
    WorkoutLog? target;
    for (final l in _allLogs) {
      if (l.id == logId) {
        target = l;
        break;
      }
    }
    await _store.deleteLog(logId);
    await loadDay(userId);
    return target;
  }

  /// Khôi phục buổi tập vừa xóa (Hoàn tác).
  Future<void> restoreLog(WorkoutLog log) async {
    await _store.insertLog(log);
    await loadDay(log.userId);
  }

  // ── Quản lý Chương trình tập tùy chỉnh (`CustomWorkoutPlan`) ───────────────

  Future<CustomWorkoutPlan> saveCustomPlan({
    required String userId,
    String? id,
    required String name,
    String description = '',
    String category = 'Tùy chỉnh',
    WorkoutIntensity intensity = WorkoutIntensity.moderate,
    int restSeconds = 30,
    required List<ConfiguredExercise> exercises,
  }) async {
    final trimmedName =
        name.trim().isEmpty ? 'Chương trình tự tạo' : name.trim();
    final existing = id == null
        ? null
        : _customPlans.where((p) => p.id == id).firstOrNull;
    final plan = CustomWorkoutPlan(
      id: id ?? _nextId('plan'),
      userId: userId,
      name: trimmedName,
      description: description.trim(),
      category: category,
      intensity: intensity,
      restSeconds: restSeconds.clamp(5, 180),
      exercises: exercises,
      createdAt: existing?.createdAt ?? DateTime.now(),
    );
    await _store.saveCustomPlan(plan);
    _customPlans = await _store.customPlans(userId);
    notifyListeners();
    return plan;
  }

  Future<CustomWorkoutPlan?> deleteCustomPlan(
    String userId,
    String planId,
  ) async {
    final target = _customPlans.where((p) => p.id == planId).firstOrNull;
    await _store.deleteCustomPlan(planId);
    _customPlans = await _store.customPlans(userId);
    notifyListeners();
    return target;
  }

  Future<void> restoreCustomPlan(CustomWorkoutPlan plan) async {
    await _store.saveCustomPlan(plan);
    _customPlans = await _store.customPlans(plan.userId);
    notifyListeners();
  }

  // ── Cài đặt Mục tiêu tuần & ngày ───────────────────────────────────────────

  Future<void> updateGoalSettings(
    String userId,
    WorkoutGoalSettings settings,
  ) async {
    _goalSettings = settings;
    await _store.setSetting(userId, keyGoalSettings, settings.encode());
    notifyListeners();
  }

  // ── Tìm kiếm Thư viện bài tập & Tra cứu API ────────────────────────────────

  List<ExerciseItem> searchExercises({
    String keyword = '',
    String? muscleGroup,
    WorkoutIntensity? difficulty,
  }) {
    return ExerciseCatalogSource.instance.search(
      keyword: keyword,
      muscleGroup: muscleGroup,
      difficulty: difficulty,
    );
  }

  Future<List<ExerciseItem>> searchOnlineExercises(String keyword) {
    return _apiService.searchOnline(keyword);
  }

  // ── Đồng bộ Cloud Firestore ────────────────────────────────────────────────

  Future<bool> syncNow(String userId) async {
    final syncable = _syncable;
    if (syncable != null) {
      return syncable.syncUp(userId);
    }
    return false;
  }

  Future<void> retrySync(String userId) async {
    final syncable = _syncable;
    if (syncable != null && syncable.canSync) {
      await syncable.syncUp(userId);
    }
  }

  Future<int> restoreFromCloud(String userId) async {
    final syncable = _syncable;
    if (syncable == null) return 0;
    final changed = await syncable.syncDown(userId);
    await loadDay(userId);
    return changed;
  }

  // ── Quản lý Cây Kỹ Năng & Kỷ Lục Cá Nhân (PR) Calisthenics ──────────────────

  /// Bật / tắt trạng thái đã mở khóa một bậc kỹ năng trong Skill Tree.
  Future<void> toggleSkillStepUnlocked(String userId, String stepId) async {
    _calisthenicsRecords = _calisthenicsRecords.toggleStep(stepId);
    await _store.setSetting(
      userId,
      keyCalisthenicsRecords,
      _calisthenicsRecords.encode(),
    );
    notifyListeners();
  }

  /// Đánh dấu hoàn thành 1 ngày (`dayNumber` 1..14) trong lộ trình của [step].
  /// Tự động mở khóa (Up Level) khi hoàn thành đủ [step.requiredDays] ngày và trả về `true` nếu vừa lên cấp.
  Future<bool> completeSkillTrainingDay(
    String userId, {
    required SkillProgressionStep step,
    required int dayNumber,
  }) async {
    final wasUnlocked = _calisthenicsRecords.isUnlocked(step.id);
    _calisthenicsRecords =
        _calisthenicsRecords.markStepDayCompleted(step, dayNumber);
    await _store.setSetting(
      userId,
      keyCalisthenicsRecords,
      _calisthenicsRecords.encode(),
    );
    notifyListeners();
    return !wasUnlocked && _calisthenicsRecords.isUnlocked(step.id);
  }

  /// Lưu kết quả chọn mốc cấp độ 4 trụ cột (`A` → `H+`) VÀ đồng bộ ngay
  /// trạng thái mở khóa các bậc tương ứng trên toàn bộ 12 cây kỹ năng tĩnh.
  Future<void> saveCalisthenicsLevelTest(
    String userId,
    Map<LeveragePillar, LeverageGrade> grades,
  ) async {
    final nextUnlocked = Set<String>.from(_calisthenicsRecords.unlockedSteps);

    for (final tree in CalisthenicsCatalog.staticSkillTrees) {
      final pillar = CalisthenicsCatalog.pillarForTree(tree.id);
      final chosen = grades[pillar];
      if (chosen == null) continue;
      for (final step in tree.coreSteps) {
        final stepGrade = step.grade ??
            LeverageProgressionGraph.metaForId(step.exerciseId)?.grade;
        if (stepGrade == null) continue;
        if (stepGrade.index <= chosen.index) {
          nextUnlocked.add(step.id);
        } else if (_calisthenicsRecords.completedDayCount(step.id) <
            step.requiredDays) {
          nextUnlocked.remove(step.id);
        }
      }
    }

    _calisthenicsRecords = CalisthenicsRecords(
      maxReps: _calisthenicsRecords.maxReps,
      maxHoldSeconds: _calisthenicsRecords.maxHoldSeconds,
      unlockedSteps: nextUnlocked,
      stepCompletedDays: _calisthenicsRecords.stepCompletedDays,
      pillarGrades: {
        for (final e in _calisthenicsRecords.pillarGrades.entries) e.key: e.value,
        for (final e in grades.entries) e.key.id: e.value.label,
      },
      levelTestedAt: DateTime.now(),
    );
    await _store.setSetting(
      userId,
      keyCalisthenicsRecords,
      _calisthenicsRecords.encode(),
    );
    notifyListeners();
  }

  /// Cập nhật kỷ lục cá nhân (Max Reps hoặc Max Hold giây).
  /// Trả về `true` nếu lập kỷ lục mới cao hơn kỷ lục cũ.
  Future<bool> updatePersonalRecord(
    String userId, {
    required String key,
    required int value,
    required bool isHold,
    bool onlyIfGreater = false,
  }) async {
    final prev = _calisthenicsRecords.valueOf(key, isHold: isHold);
    final isNewPr = value > prev;
    if (onlyIfGreater && !isNewPr) return false;
    _calisthenicsRecords = _calisthenicsRecords.withRecord(
      key: key,
      value: value,
      isHold: isHold,
    );
    await _store.setSetting(
      userId,
      keyCalisthenicsRecords,
      _calisthenicsRecords.encode(),
    );
    notifyListeners();
    return isNewPr;
  }

  void clear() {
    _activeUserId = null;
    _todayLogs = const [];
    _allLogs = const [];
    _customPlans = const [];
    _goalSettings = const WorkoutGoalSettings();
    _calisthenicsRecords = const CalisthenicsRecords();
    notifyListeners();
  }
}
