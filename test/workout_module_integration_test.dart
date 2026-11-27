import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:healthcare/data/app_scope.dart';
import 'package:healthcare/data/auth_repository.dart';
import 'package:healthcare/data/auth_scope.dart';
import 'package:healthcare/data/exercise_catalog_source.dart';
import 'package:healthcare/data/workout_repository.dart';
import 'package:healthcare/models/workout.dart';
import 'package:healthcare/screens/custom_workout_screens.dart';
import 'package:healthcare/screens/landscape/workout_landscape_view.dart';
import 'package:healthcare/screens/workout_history_sheet.dart';
import 'package:healthcare/services/workout_reminder_service.dart';
import 'package:healthcare/services/workout_report_service.dart';
import 'package:healthcare/widgets/adaptive_layout.dart';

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

  group('Giao diện nằm ngang (Landscape) module Tập luyện', () {
    setUp(() {
      AuthRepository.simulatedLatency = Duration.zero;
      SharedPreferences.setMockInitialValues({});
      PaintingBinding.instance.imageCache.maximumSize = 20;
    });

    tearDown(() {
      AuthRepository.simulatedLatency = const Duration(milliseconds: 450);
      PaintingBinding.instance.imageCache.clear();
      PaintingBinding.instance.imageCache.clearLiveImages();
    });

    Future<void> pumpFrames(
      WidgetTester tester, {
      int count = 8,
      Duration step = const Duration(milliseconds: 80),
    }) async {
      for (var i = 0; i < count; i++) {
        await tester.pump(step);
      }
    }

    testWidgets(
      'Toàn bộ luồng Tập luyện xoay ngang (844x390): WorkoutLandscapeView 2 cột, Báo cáo, Chi tiết, ActiveWorkout, Tự tạo & Lịch sử không tràn',
      (tester) async {
        tester.view.physicalSize = const Size(844, 390);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        final auth = AuthRepository();
        final appData = AppData();
        addTearDown(() {
          appData.dispose();
          auth.dispose();
        });

        await auth.register(
          fullName: 'Huỳnh Công Tạo',
          email: 'huynhcongtao2026@gmail.com',
          password: 'password123',
          confirmPassword: 'password123',
        );
        final user = await auth.login(
          email: 'huynhcongtao2026@gmail.com',
          password: 'password123',
        );
        await appData.workout.loadCatalog();
        await appData.workout.loadForUser(user.id, seedIfEmpty: true);

        await tester.pumpWidget(
          AuthScope(
            repository: auth,
            child: AppScope(
              data: appData,
              child: const MaterialApp(
                home: Scaffold(
                  body: Padding(
                    // Mô phỏng thanh điều hướng bên của MainScreen
                    padding: EdgeInsets.only(left: 105),
                    child: WorkoutLandscapeView(),
                  ),
                ),
              ),
            ),
          ),
        );
        await pumpFrames(tester);

        expect(find.byType(WorkoutLandscapeView), findsOneWidget);
        expect(find.byType(AdaptiveTwoPane), findsOneWidget);
        expect(find.text('Bài tập & Nhóm cơ'), findsOneWidget);
        expect(find.text('Báo cáo & Phân tích'), findsOneWidget);

        // 1. Chuyển sang chế độ Báo cáo & Phân tích trên cột phải
        await tester.tap(find.text('Báo cáo & Phân tích'));
        await pumpFrames(tester);
        expect(find.text('Biểu đồ vận động'), findsOneWidget);

        // Chuyển lại Bài tập & Nhóm cơ
        await tester.tap(find.text('Bài tập & Nhóm cơ'));
        await pumpFrames(tester);

        // 2. Mở bảng đặt mục tiêu hàng tuần ở chế độ ngang
        await tester.ensureVisible(find.text('Mục tiêu hàng tuần'));
        await pumpFrames(tester, count: 3);
        await tester.tap(find.text('Mục tiêu hàng tuần'));
        await pumpFrames(tester);
        expect(find.text('Lưu mục tiêu'), findsOneWidget);
        await tester.ensureVisible(find.text('Lưu mục tiêu'));
        await pumpFrames(tester, count: 3);
        await tester.tap(find.text('Lưu mục tiêu'));
        await pumpFrames(tester);

        // 3. Mở Kho 52+ động tác ở chế độ ngang
        await tester.ensureVisible(
          find.byTooltip('Kho 52+ động tác & Tra cứu WGER'),
        );
        await pumpFrames(tester, count: 3);
        await tester.tap(find.byTooltip('Kho 52+ động tác & Tra cứu WGER'));
        await pumpFrames(tester);
        expect(find.textContaining('Kho bài tập'), findsOneWidget);
        await tester.tap(find.byIcon(Icons.close_rounded));
        await pumpFrames(tester);

        // 4. Mở Nhật ký & Lịch tháng ở chế độ ngang
        await tester.ensureVisible(find.text('Lịch tháng >'));
        await pumpFrames(tester, count: 3);
        await tester.tap(find.text('Lịch tháng >'));
        await pumpFrames(tester);
        expect(find.byType(WorkoutHistoryScreen), findsOneWidget);
        await tester.tap(find.byIcon(Icons.arrow_back_rounded));
        await pumpFrames(tester);

        // 5. Mở Chương trình tự tạo -> Thiết kế chương trình -> Thêm bài ở chế độ ngang
        await tester.ensureVisible(find.text('Lộ trình tự tạo của bạn'));
        await pumpFrames(tester, count: 3);
        await tester.tap(find.text('Lộ trình tự tạo của bạn'));
        await pumpFrames(tester);
        expect(find.byType(CustomWorkoutListScreen), findsOneWidget);
        await tester.tap(find.text('Tạo chương trình'));
        await pumpFrames(tester);
        expect(find.byType(EditCustomWorkoutScreen), findsOneWidget);
        await tester.tap(find.text('Thêm bài'));
        await pumpFrames(tester);
        expect(find.text('Chọn bài tập thêm vào lộ trình'), findsOneWidget);
        await tester.tap(find.byIcon(Icons.close_rounded));
        await pumpFrames(tester);
        await tester.tap(find.byIcon(Icons.arrow_back_rounded));
        await pumpFrames(tester);
        await tester.tap(find.byIcon(Icons.arrow_back_rounded));
        await pumpFrames(tester);

        // 6. Mở Chi tiết lộ trình -> Bắt đầu tập -> Chuẩn bị -> Tập -> Nghỉ -> Hoàn thành
        await tester.ensureVisible(find.text('Bụng Trung bình'));
        await pumpFrames(tester, count: 4);
        await tester.tap(find.text('Bụng Trung bình'));
        await pumpFrames(tester);
        expect(find.text('Khởi đầu tập luyện'), findsOneWidget);

        await tester.tap(find.text('Khởi đầu tập luyện'));
        await pumpFrames(tester, count: 4);
        expect(find.text('ĐÃ SẴN SÀNG TẬP!'), findsOneWidget);

        // Bỏ qua chuẩn bị -> vào bài tập đầu tiên
        await tester.tap(find.byTooltip('Bắt đầu ngay'));
        await pumpFrames(tester, count: 4);

        // Kiểm tra hộp thoại tạm dừng không bị tràn khi xoay ngang
        await tester.tap(find.byTooltip('Quay lại'));
        await pumpFrames(tester, count: 4);
        expect(find.text('Tiếp tục tập luyện'), findsOneWidget);
        await tester.tap(find.text('Tiếp tục tập luyện'));
        await pumpFrames(tester, count: 4);

        // Hoàn thành bài 1 -> chuyển sang màn Nghỉ ngơi
        if (find.byIcon(Icons.check_rounded).evaluate().isNotEmpty) {
          await tester.tap(find.byIcon(Icons.check_rounded));
        } else {
          await tester.tap(find.byIcon(Icons.skip_next_rounded));
        }
        await pumpFrames(tester, count: 4);
        expect(find.text('NGHỈ NGƠI & HÍT THỞ SÂU'), findsOneWidget);

        // Lưu phần đã tập & Kết thúc -> màn Hoàn thành 2 cột
        await tester.tap(find.byTooltip('Quay lại'));
        await pumpFrames(tester, count: 4);
        await tester.ensureVisible(find.text('Lưu phần đã tập & Kết thúc'));
        await pumpFrames(tester, count: 3);
        await tester.tap(find.text('Lưu phần đã tập & Kết thúc'));
        await pumpFrames(tester, count: 6);
        expect(find.text('Hoàn tất & Lưu nhật ký'), findsOneWidget);

        await tester.ensureVisible(find.text('Hoàn tất & Lưu nhật ký'));
        await pumpFrames(tester, count: 3);
        await tester.tap(find.text('Hoàn tất & Lưu nhật ký'));
        await pumpFrames(tester, count: 4);
      },
    );

    testWidgets(
      'Màn hình ngang siêu nhỏ (640x360 có thanh điều hướng bên): WorkoutLandscapeView & Báo cáo không tràn 1 pixel nào',
      (tester) async {
        tester.view.physicalSize = const Size(640, 360);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        final auth = AuthRepository();
        final appData = AppData();
        addTearDown(() {
          appData.dispose();
          auth.dispose();
        });

        await appData.workout.loadCatalog();
        await appData.workout.loadForUser('u1', seedIfEmpty: true);
        await appData.workout.saveCustomPlan(
          userId: 'u1',
          name: 'Lộ trình HIIT Toàn thân buổi sáng',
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

        await tester.pumpWidget(
          AuthScope(
            repository: auth,
            child: AppScope(
              data: appData,
              child: const MaterialApp(
                home: Scaffold(
                  body: Padding(
                    // Mô phỏng thanh điều hướng bên chiếm 105px ở màn 640x360
                    padding: EdgeInsets.only(left: 105),
                    child: WorkoutLandscapeView(),
                  ),
                ),
              ),
            ),
          ),
        );
        await pumpFrames(tester);

        expect(find.byType(WorkoutLandscapeView), findsOneWidget);
        expect(
          find.text('Lộ trình HIIT Toàn thân buổi sáng'),
          findsOneWidget,
        );

        // Chuyển sang Báo cáo & Phân tích ở cột hẹp 640x360
        await tester.tap(find.text('Báo cáo & Phân tích'));
        await pumpFrames(tester);
        expect(find.text('Biểu đồ vận động'), findsOneWidget);
      },
    );
  });
}
