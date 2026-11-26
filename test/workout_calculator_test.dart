import 'package:flutter_test/flutter_test.dart';

import 'package:healthcare/models/workout.dart';
import 'package:healthcare/utils/workout_calculator.dart';

WorkoutLog _log(
  String id,
  DateTime at, {
  String category = 'Bụng',
  int minutes = 20,
  int kcal = 150,
  WorkoutFeedback feedback = WorkoutFeedback.justRight,
}) {
  return WorkoutLog(
    id: id,
    userId: 'u1',
    workoutId: 'wk-$id',
    workoutName: '$category cơ bản',
    minutes: minutes,
    caloriesBurned: kcal,
    completedAt: at,
    category: category,
    feedback: feedback,
  );
}

void main() {
  group('Công thức ACSM MET & chuẩn hóa tiếng Việt', () {
    test('tính đúng năng lượng đốt theo MET, cân nặng và thời gian', () {
      // MET 6.0, 60 kg, 30 phút (1800 giây) => 6 * 3.5 * 60 / 200 * 30 = 189 kcal
      final kcal = WorkoutCalculator.estimateCalories(
        met: 6.0,
        weightKg: 60.0,
        durationSeconds: 1800,
      );
      expect(kcal, 189);
    });

    test('bỏ dấu tiếng Việt chính xác để tìm kiếm bài tập', () {
      expect(
        WorkoutCalculator.normalizeVietnamese('  Gập Bụng Cơ Bản  '),
        'gap bung co ban',
      );
      expect(
        WorkoutCalculator.normalizeVietnamese('Đẩy vai chữ Y'),
        'day vai chu y',
      );
    });
  });

  group('Chuỗi ngày liên tiếp (Streak) & Lịch tuần', () {
    test('tính đúng chuỗi hiện tại, kỷ lục cá nhân và ngày tập trong tuần', () {
      final now = DateTime(2026, 11, 26, 18, 0); // Thứ Năm
      final logs = [
        // Chuỗi cũ 4 ngày hồi đầu tháng
        _log('old1', DateTime(2026, 11, 2, 8)),
        _log('old2', DateTime(2026, 11, 3, 8)),
        _log('old3', DateTime(2026, 11, 4, 8)),
        _log('old4', DateTime(2026, 11, 5, 8)),
        // Chuỗi hiện tại 3 ngày liên tiếp (24, 25, 26/11)
        _log('cur1', DateTime(2026, 11, 24, 7)),
        _log('cur2', DateTime(2026, 11, 25, 7)),
        _log('cur3', DateTime(2026, 11, 26, 7)),
      ];

      final streak = WorkoutCalculator.computeStreak(
        logs,
        weeklyDaysGoal: 4,
        firstDayOfWeek: DateTime.monday,
        now: now,
      );

      expect(streak.currentStreak, 3);
      expect(streak.bestStreak, 4);
      expect(streak.totalActiveDays, 7);
      expect(streak.thisWeekActiveDays, 3); // T3, T4, T5 trong tuần bắt đầu 23/11
      expect(streak.weekStart, DateTime(2026, 11, 23));
    });

    test('hôm nay chưa tập nhưng hôm qua có tập thì chuỗi chưa bị đứt', () {
      final now = DateTime(2026, 11, 26, 10, 0);
      final logs = [
        _log('d1', DateTime(2026, 11, 24, 17)),
        _log('d2', DateTime(2026, 11, 25, 17)),
      ];

      final streak = WorkoutCalculator.computeStreak(logs, now: now);
      expect(streak.currentStreak, 2);
      expect(streak.bestStreak, 2);
    });
  });

  group('Phân tích kỳ báo cáo, nhóm cơ & lời khuyên', () {
    test('cảnh báo mất cân bằng khi chỉ tập 1 nhóm cơ nhiều buổi', () {
      final logs = [
        _log('1', DateTime(2026, 11, 24), category: 'Bụng', feedback: WorkoutFeedback.hard),
        _log('2', DateTime(2026, 11, 25), category: 'Bụng', feedback: WorkoutFeedback.hard),
        _log('3', DateTime(2026, 11, 26), category: 'Bụng', feedback: WorkoutFeedback.justRight),
      ];

      final summary = WorkoutCalculator.summarizePeriod(
        logs,
        from: DateTime(2026, 11, 20),
        to: DateTime(2026, 11, 26),
      );

      expect(summary.totalSessions, 3);
      expect(summary.totalMinutes, 60);
      expect(summary.totalCalories, 450);
      expect(summary.muscleBreakdown.single.category, 'Bụng');
      expect(summary.muscleBreakdown.single.ratio, 1.0);
      expect(
        summary.insights.any((i) => i.tone == WorkoutInsightTone.warning),
        isTrue,
      );
    });

    test('mở khóa đúng các huy hiệu thành tích tập luyện', () {
      final logs = List.generate(
        10,
        (i) => _log(
          's$i',
          DateTime(2026, 11, 15 + i),
          minutes: 35,
          kcal: 200,
        ),
      );

      final ach = WorkoutCalculator.computeAchievements(
        allLogs: logs,
        customPlanCount: 1,
        now: DateTime(2026, 11, 24, 20),
      );

      expect(ach.totalSessions, 10);
      expect(ach.totalCalories, 2000);
      expect(ach.totalMinutes, 350);
      expect(ach.bestStreak, 10);
      // Mở khóa đủ 7/8 huy hiệu (chỉ còn huy hiệu 5.000 kcal)
      expect(ach.unlockedCount, 7);
    });
  });
}
