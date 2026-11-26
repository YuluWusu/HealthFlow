import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:healthcare/data/exercise_catalog_source.dart';
import 'package:healthcare/data/workout_repository.dart';
import 'package:healthcare/models/workout.dart';
import 'package:healthcare/services/workout_reminder_service.dart';
import 'package:healthcare/services/workout_report_service.dart';

void main() {
  group('WorkoutRepository nghiệp vụ nâng cao', () {
    test('hoàn thành bài tập tính kcal theo cân nặng ACSM, xóa và hoàn tác', () async {
      final repo = WorkoutRepository();
      await repo.loadCatalog();
      final cardio = repo.catalog.firstWhere((w) => w.id == 'workout-cardio-nhe');

      final log = await repo.completeWorkout(
        userId: 'u1',
        workout: cardio,
        actualSeconds: 20 * 60,
        userWeightKg: 70.0,
        exercisesCompleted: 5,
        feedback: WorkoutFeedback.justRight,
        note: 'Rất khỏe',
      );

      expect(log.caloriesBurned, greaterThan(0));
      expect(repo.todayLogs.length, 1);
      expect(repo.todayLogs.single.note, 'Rất khỏe');

      // Xóa & Hoàn tác
      final deleted = await repo.deleteLog('u1', log.id);
      expect(deleted, isNotNull);
      expect(repo.todayLogs, isEmpty);

      await repo.restoreLog(deleted!);
      expect(repo.todayLogs.length, 1);
    });

    test('quản lý chương trình tùy chỉnh và cài đặt mục tiêu tuần', () async {
      final repo = WorkoutRepository();
      await repo.loadForUser('u1');

      final savedPlan = await repo.saveCustomPlan(
        userId: 'u1',
        name: 'Bụng 6 múi tại nhà',
        restSeconds: 25,
        exercises: const [
          ConfiguredExercise(
            exerciseId: 'plank',
            name: 'Plank',
            reps: '00:45',
            imageAsset: 'assets/images/exercise/exercise_plank.png',
          ),
        ],
      );

      expect(repo.customPlans.single.name, 'Bụng 6 múi tại nhà');

      await repo.updateGoalSettings(
        'u1',
        const WorkoutGoalSettings(
          weeklyDaysGoal: 5,
          firstDayOfWeek: DateTime.sunday,
          dailyMinuteGoal: 45,
        ),
      );
      expect(repo.goalSettings.weeklyDaysGoal, 5);
      expect(repo.effectiveDailyMinuteGoal, 45);

      final removed = await repo.deleteCustomPlan('u1', savedPlan.id);
      expect(removed?.id, savedPlan.id);
      expect(repo.customPlans, isEmpty);

      await repo.restoreCustomPlan(removed!);
      expect(repo.customPlans.length, 1);
    });

    test('tìm kiếm kho 52+ động tác không dấu tiếng Việt và lọc nhóm cơ', () {
      final repo = WorkoutRepository();
      expect(repo.exerciseCatalog.length, greaterThanOrEqualTo(50));

      final abs = repo.searchExercises(keyword: 'gap bung');
      expect(abs.any((e) => e.id == 'abs_crunch'), isTrue);

      final chestIntense = repo.searchExercises(
        muscleGroup: 'Ngực',
        difficulty: WorkoutIntensity.intense,
      );
      expect(chestIntense, isNotEmpty);
      expect(chestIntense.every((e) => e.muscleGroup == 'Ngực'), isTrue);
    });
  });

  group('ExerciseApiService (WGER REST API)', () {
    test('phân tích JSON kết quả WGER và lưu đệm theo từ khóa', () async {
      var callCount = 0;
      final client = MockClient((request) async {
        callCount++;
        final payload = {
          'suggestions': [
            {
              'value': 'Barbell Bench Press',
              'data': {
                'id': 192,
                'name': 'Barbell Bench Press',
                'category': 'Chest',
              },
            },
          ],
        };
        return http.Response.bytes(
          utf8.encode(jsonEncode(payload)),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      });

      final api = ExerciseApiService(client: client);
      final first = await api.searchOnline('ngực');
      final second = await api.searchOnline('ngực');

      expect(first.length, 1);
      expect(first.single.name, 'Barbell Bench Press');
      expect(first.single.muscleGroup, 'Ngực');
      expect(first.single.source, 'wger');
      expect(second.length, 1);
      expect(callCount, 1); // Lần 2 lấy từ bộ nhớ đệm
    });

    test('mất mạng ném ExerciseApiException tiếng Việt rõ ràng', () async {
      final client = MockClient((_) async => throw const SocketException('offline'));
      final api = ExerciseApiService(client: client);

      expect(
        () => api.searchOnline('plank'),
        throwsA(isA<ExerciseApiException>()),
      );
    });
  });

  group('Nhắc nhở & Xuất báo cáo CSV / PDF A4', () {
    test('mã hóa và giải mã cấu hình nhắc nhở tập luyện', () {
      const cfg = WorkoutReminderConfig(
        enabled: true,
        hour: 6,
        minute: 45,
        customNote: 'Dậy tập bụng 15 phút!',
      );
      final decoded = WorkoutReminderConfig.decode(cfg.encode());
      expect(decoded.enabled, isTrue);
      expect(decoded.hour, 6);
      expect(decoded.minute, 45);
      expect(decoded.timeLabel, '06:45');
      expect(decoded.customNote, 'Dậy tập bụng 15 phút!');
    });

    test('xuất CSV và dựng tệp PDF A4 tiếng Việt bằng font BeVietnamPro', () async {
      final logs = [
        WorkoutLog(
          id: 'r1',
          userId: 'u1',
          workoutId: 'Bụng_beginner',
          workoutName: 'Bụng Người bắt đầu',
          minutes: 16,
          caloriesBurned: 95,
          completedAt: DateTime(2026, 11, 25, 7, 30),
          category: 'Bụng',
          intensity: WorkoutIntensity.light,
          feedback: WorkoutFeedback.justRight,
          note: 'Tốt',
        ),
      ];

      final csv = WorkoutReportService.buildCsv(
        logs: logs,
        from: DateTime(2026, 11, 20),
        to: DateTime(2026, 11, 26),
        weeklyDaysGoal: 4,
      );
      expect(csv, contains('Bụng Người bắt đầu'));
      expect(csv, contains('TỔNG KẾT KỲ'));

      final regBytes = await File(
        'assets/fonts/BeVietnamPro_400Regular.ttf',
      ).readAsBytes();
      final boldBytes = await File(
        'assets/fonts/BeVietnamPro_700Bold.ttf',
      ).readAsBytes();

      final pdfBytes = await WorkoutReportService.buildPdfBytes(
        logs: logs,
        from: DateTime(2026, 11, 20),
        to: DateTime(2026, 11, 26),
        userName: 'Huỳnh Công Tạo',
        weeklyDaysGoal: 4,
        currentStreak: 3,
        bestStreak: 5,
        regularFont: ByteData.sublistView(regBytes),
        boldFont: ByteData.sublistView(boldBytes),
      );

      // Tệp PDF hợp lệ bắt đầu bằng chữ ký "%PDF-"
      expect(pdfBytes.length, greaterThan(1000));
      expect(String.fromCharCodes(pdfBytes.sublist(0, 5)), '%PDF-');
    });
  });
}
