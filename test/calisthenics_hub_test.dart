import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:healthcare/data/account_store.dart';
import 'package:healthcare/data/app_scope.dart';
import 'package:healthcare/data/auth_repository.dart';
import 'package:healthcare/data/auth_scope.dart';
import 'package:healthcare/data/calisthenics_catalog.dart';
import 'package:healthcare/data/db/app_database.dart';
import 'package:healthcare/data/sqflite_workout_store.dart';
import 'package:healthcare/data/synced_workout_store.dart';
import 'package:healthcare/data/workout_remote.dart';
import 'package:healthcare/data/workout_repository.dart';
import 'package:healthcare/models/calisthenics_models.dart';
import 'package:healthcare/models/workout.dart';
import 'package:healthcare/screens/about_app_screen.dart';
import 'package:healthcare/screens/about_team_screen.dart';
import 'package:healthcare/screens/calisthenics_skill_screen.dart';
import 'package:healthcare/screens/calisthenics_timer_screen.dart';
import 'package:healthcare/screens/workout_screen.dart';
import 'package:healthcare/services/workout_reminder_service.dart';
import 'package:healthcare/theme/app_theme.dart';
import 'package:healthcare/utils/workout_calculator.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    AuthRepository.simulatedLatency = Duration.zero;
  });

  group('Calisthenics Models, Catalog & Repository', () {
    test('kho bài tập mở rộng chứa đầy đủ các skill, bổ trợ & biến thể nâng cấp', () {
      final repo = WorkoutRepository();
      expect(repo.exerciseCatalog.length, greaterThanOrEqualTo(90));

      final ids = {for (final e in repo.exerciseCatalog) e.id};
      expect(ids, containsAll(<String>[
        'diamond_pushup',
        'archer_pushup',
        'pseudo_planche_pushup',
        'planche_lean_hold',
        'tuck_planche_pushup',
        'strict_pullup',
        'wide_pullup',
        'commando_pullup',
        'bar_muscle_up',
        'tuck_planche',
        'full_planche',
        'planche_airplane_hold',
        'maltese_hold',
        'one_arm_planche_hold',
        'tuck_front_lever',
        'front_lever_raise',
        'tuck_front_lever_row',
        'full_front_lever',
        'front_lever_pullup',
        'front_lever_touch',
        'sat_hold',
        'skin_the_cat',
        'tuck_back_lever',
        'full_back_lever',
        'human_flag_hold',
        'iron_cross_hold',
        'victorian_hold',
        'freestanding_handstand',
        'handstand_pushup',
        'lsit_hold',
        'dragon_flag',
        'pistol_squat',
      ]));

      final plancheTree =
          CalisthenicsCatalog.skillTrees.firstWhere((t) => t.id == 'planche');
      final plancheNames = {for (final s in plancheTree.steps) s.name};
      expect(plancheNames, containsAll(<String>[
        'Tuck Planche',
        'Tuck Advance Planche',
        '1-Leg Planche',
        'Straddle Planche',
        'Half-Lay Planche',
        'Full Form Planche',
        'Planche Airplane',
        'Maltese',
        '1-Arm Planche',
      ]));

      // Mọi bài tập, cây kỹ năng và giáo án đều trỏ tới file ảnh tồn tại thực tế
      for (final ex in repo.exerciseCatalog) {
        expect(
          File(ex.imageAsset).existsSync(),
          isTrue,
          reason: 'Thiếu file ảnh ${ex.imageAsset} cho bài ${ex.id}',
        );
      }
      expect(
        repo.exerciseCatalog
            .firstWhere((e) => e.id == 'archer_pullup')
            .imageAsset,
        'assets/images/exercise/exercise_archer_pullup.png',
      );
      expect(
        repo.exerciseCatalog
            .firstWhere((e) => e.id == 'full_planche')
            .imageAsset,
        'assets/images/exercise/exercise_full_planche.png',
      );
      for (final tree in CalisthenicsCatalog.skillTrees) {
        expect(
          File(tree.imageAsset).existsSync(),
          isTrue,
          reason: 'Thiếu file ảnh ${tree.imageAsset} cho skill ${tree.id}',
        );
        for (final step in tree.steps) {
          for (final drill in step.buildDayPlan(3).exercises) {
            expect(
              File(drill.imageAsset).existsSync(),
              isTrue,
              reason: 'Thiếu file ảnh ${drill.imageAsset} trong ${step.id}',
            );
          }
        }
      }
      for (final preset in [
        ...CalisthenicsCatalog.basicWorkouts,
        ...CalisthenicsCatalog.supplementaryWorkouts,
      ]) {
        final w = preset.toWorkout();
        expect(File(w.imageAsset!).existsSync(), isTrue);
        for (final drill in preset.exercises) {
          expect(File(drill.imageAsset).existsSync(), isTrue);
        }
      }
    });

    test('lộ trình 14 ngày / level khóa tuần tự và tự động Up Level khi đủ 14 ngày', () async {
      final repo = WorkoutRepository();
      await repo.loadForUser('u_14day');

      final plancheTree =
          CalisthenicsCatalog.skillTrees.firstWhere((t) => t.id == 'planche');
      final step1 = plancheTree.coreSteps[0];
      final step2 = plancheTree.coreSteps[1];

      // Ban đầu bậc 1 mở sẵn, bậc 2 bị khóa tuần tự
      expect(repo.calisthenicsRecords.isStepPlayable(plancheTree, step1), isTrue);
      expect(repo.calisthenicsRecords.isStepPlayable(plancheTree, step2), isFalse);

      // Lịch 14 ngày phải sinh bài tập chi tiết cho mỗi ngày 1..14
      final day1Plan = step2.buildDayPlan(1);
      final day14Plan = step2.buildDayPlan(14);
      expect(day1Plan.dayNumber, 1);
      expect(day14Plan.dayNumber, 14);
      expect(day14Plan.exercises, isNotEmpty);

      // Tập từ ngày 1 đến ngày 13 chưa tự động lên cấp
      for (var d = 1; d <= 13; d++) {
        final leveledUp = await repo.completeSkillTrainingDay(
          'u_14day',
          step: step1,
          dayNumber: d,
        );
        expect(leveledUp, isFalse);
      }
      expect(repo.calisthenicsRecords.completedDayCount(step1.id), 13);
      expect(repo.calisthenicsRecords.isUnlocked(step1.id), isFalse);

      // Hoàn thành ngày 14 -> Tự động mở khóa bậc 1 và cho phép tập bậc 2
      final didLevelUp = await repo.completeSkillTrainingDay(
        'u_14day',
        step: step1,
        dayNumber: 14,
      );
      expect(didLevelUp, isTrue);
      expect(repo.calisthenicsRecords.isUnlocked(step1.id), isTrue);
      expect(repo.calisthenicsRecords.isStepPlayable(plancheTree, step2), isTrue);

      // Encode -> Decode bảo toàn tiến độ ngày tập
      final decoded =
          CalisthenicsRecords.decode(repo.calisthenicsRecords.encode());
      expect(decoded.completedDayCount(step1.id), 14);
      expect(decoded.isUnlocked(step1.id), isTrue);
    });

    test('công thức tính Calo khoa học tăng theo tạ Street-Lifting và cân nặng', () {
      final bodyweightKcal = WorkoutCalculator.estimateCalisthenicsCalories(
        baseMet: 7.5,
        bodyWeightKg: 65,
        durationSeconds: 1800,
        addedWeightKg: 0,
      );
      final weighted10Kcal = WorkoutCalculator.estimateCalisthenicsCalories(
        baseMet: 7.5,
        bodyWeightKg: 65,
        durationSeconds: 1800,
        addedWeightKg: 10,
      );
      final weighted20Kcal = WorkoutCalculator.estimateCalisthenicsCalories(
        baseMet: 7.5,
        bodyWeightKg: 65,
        durationSeconds: 1800,
        addedWeightKg: 20,
      );
      expect(weighted10Kcal, greaterThan(bodyweightKcal));
      expect(weighted20Kcal, greaterThan(weighted10Kcal));
    });

    test('lưu và đọc kỷ lục PR + mở khóa bậc Skill Tree + tính cấp bậc Rank', () async {
      final repo = WorkoutRepository();
      await repo.loadForUser('u_cali');

      expect(repo.streetRank.level, 1);

      final isNewPullPr = await repo.updatePersonalRecord(
        'u_cali',
        key: 'pullup',
        value: 18,
        isHold: false,
      );
      expect(isNewPullPr, isTrue);

      final isNewPlanchePr = await repo.updatePersonalRecord(
        'u_cali',
        key: 'planche',
        value: 12,
        isHold: true,
        onlyIfGreater: true,
      );
      expect(isNewPlanchePr, isTrue);

      final lowerAttempt = await repo.updatePersonalRecord(
        'u_cali',
        key: 'planche',
        value: 8,
        isHold: true,
        onlyIfGreater: true,
      );
      expect(lowerAttempt, isFalse);
      expect(
        repo.calisthenicsRecords.valueOf('planche', isHold: true),
        12,
      );

      final firstTree = CalisthenicsCatalog.skillTrees.first;
      for (final step in firstTree.steps) {
        await repo.toggleSkillStepUnlocked('u_cali', step.id);
      }
      expect(
        repo.calisthenicsRecords.unlockedCountForTree(firstTree),
        firstTree.steps.length,
      );
      expect(repo.streetRank.level, greaterThanOrEqualTo(2));

      final decoded =
          CalisthenicsRecords.decode(repo.calisthenicsRecords.encode());
      expect(decoded.valueOf('pullup', isHold: false), 18);
      expect(decoded.valueOf('planche', isHold: true), 12);
      expect(decoded.unlockedSteps.length, firstTree.steps.length);
    });

    test('Skill Động bao gồm Swing 180/360, Ollie, Baby Giant, Geinger với lịch 14 ngày', () {
      final dynamicTrees = CalisthenicsCatalog.dynamicSkillTrees;
      expect(dynamicTrees.length, greaterThanOrEqualTo(4));
      final names = {for (final t in dynamicTrees) t.name};
      expect(names, containsAll(<String>[
        'Swing 180 & Swing 360',
        'Ollie & Bar Hops',
        'Baby Giant & Giant Circle',
        'Geinger & Release Moves',
      ]));
      for (final tree in dynamicTrees) {
        expect(tree.isDynamic, isTrue);
        expect(tree.coreSteps.length, greaterThanOrEqualTo(4));
        expect(tree.masterUpgrades, isNotEmpty);
        final dayPlan = tree.coreSteps.first.buildDayPlan(1);
        expect(dayPlan.exercises, isNotEmpty);
      }
    });

    test('Bài tập tự tạo tồn tại bền vững qua SQLite khi đóng & mở lại repository', () async {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
      final db = await databaseFactoryFfi.openDatabase(
        inMemoryDatabasePath,
        options: OpenDatabaseOptions(
          version: 1,
          onCreate: (db, _) => AppDatabase.createAllTables(db),
        ),
      );
      addTearDown(() async => db.close());

      final store = SyncedWorkoutStore(
        local: SqfliteWorkoutStore(db),
        remote: FirestoreWorkoutRemote(),
      );
      final repo1 = WorkoutRepository(store: store);
      await repo1.loadForUser('u_persist');
      await repo1.saveCustomPlan(
        userId: 'u_persist',
        name: 'Giáo án Planche & Xà tạ',
        description: 'Kéo xà +15kg và Lean Planche',
        category: 'Tự tạo',
        intensity: WorkoutIntensity.intense,
        restSeconds: 60,
        exercises: const [
          ConfiguredExercise(
            exerciseId: 'strict_pullup',
            name: 'Kéo xà đơn',
            reps: 'x8',
            imageAsset: 'assets/images/exercise/workout_unified.png',
            muscleGroup: 'Vai & Lưng',
            met: 8.0,
            addedWeightKg: 15,
          ),
        ],
      );
      repo1.dispose();

      // Khởi tạo lại repository mới đọc từ cùng SQLite db (mô phỏng mở lại app)
      final repo2 = WorkoutRepository(
        store: SyncedWorkoutStore(
          local: SqfliteWorkoutStore(db),
          remote: FirestoreWorkoutRemote(),
        ),
      );
      addTearDown(repo2.dispose);
      await repo2.loadForUser('u_persist');
      expect(repo2.customPlans.any((p) => p.name == 'Giáo án Planche & Xà tạ'), isTrue);
      final loaded = repo2.customPlans.firstWhere(
        (p) => p.name == 'Giáo án Planche & Xà tạ',
      );
      expect(loaded.exercises.first.addedWeightKg, 15);
    });

    test('Nhắc nhở tập luyện giữ nguyên trạng thái bật khi load lại', () async {
      await WorkoutReminderService.instance.save(
        const WorkoutReminderConfig(
          enabled: true,
          hour: 6,
          minute: 45,
          customNote: 'Tập Calisthenics sáng nào!',
        ),
      );
      await WorkoutReminderService.instance.save(
        const WorkoutReminderConfig(enabled: true, hour: 6, minute: 45, customNote: 'Tập Calisthenics sáng nào!'),
      );
      final reloaded = await WorkoutReminderService.instance.load();
      expect(reloaded.enabled, isTrue);
      expect(reloaded.timeLabel, '06:45');
      expect(reloaded.customNote, 'Tập Calisthenics sáng nào!');
    });
  });

  group('Giao diện Bài tập sinh động đa mảng & 14 ngày', () {
    testWidgets(
      'WorkoutScreen tách Nhóm cơ & Kỹ năng (Tĩnh/Động/Bổ trợ), Timer & Tạo nhanh mượt',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final auth = AuthRepository(
          accountStore: InMemoryAccountStore.withDemoAccount(),
        );
        final app = AppData();
        addTearDown(() {
          app.dispose();
          auth.dispose();
        });

        await auth.login(
          email: InMemoryAccountStore.demoEmail,
          password: InMemoryAccountStore.demoPassword,
        );
        await app.workout.loadCatalog();
        await app.workout.loadForUser(auth.currentUser!.id);

        await tester.pumpWidget(
          AuthScope(
            repository: auth,
            child: AppScope(
              data: app,
              child: MaterialApp(
                theme: AppTheme.lightTheme,
                home: const WorkoutScreen(),
              ),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 300));

        expect(find.text('Bài tập'), findsOneWidget);
        expect(find.text('Bấm giờ tập'), findsOneWidget);

        final overviewScrollable = find
            .descendant(
              of: find.byKey(const ValueKey('workout_overview_scroll')),
              matching: find.byType(Scrollable),
            )
            .first;

        // 1. Mở chế độ EMOM và chạy thử
        final emomCard = find.byKey(const ValueKey('cali_mode_card_emom'));
        await tester.scrollUntilVisible(
          emomCard,
          140,
          scrollable: overviewScrollable,
        );
        await tester.pump(const Duration(milliseconds: 100));
        await tester.tap(emomCard);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));

        expect(find.byType(CalisthenicsTimerScreen), findsOneWidget);

        // Kiểm tra nút "Tự nhập" không bị lỗi màn hình đỏ (ErrorWidget) khi đóng dialog
        final customBtn = find.text('Tự nhập');
        await tester.scrollUntilVisible(
          customBtn,
          120,
          scrollable: find
              .descendant(
                of: find.byKey(const ValueKey('cali_timer_setup_scroll')),
                matching: find.byType(Scrollable),
              )
              .first,
        );
        await tester.tap(customBtn);
        await tester.pumpAndSettle();
        expect(find.text('Tự nhập bài tập'), findsOneWidget);
        await tester.enterText(find.byType(TextField).last, 'Dip +15kg');
        await tester.tap(find.text('Chọn'));
        await tester.pumpAndSettle();
        expect(find.text('Dip +15kg'), findsWidgets);
        expect(tester.takeException(), isNull);

        final startTimerBtn =
            find.byKey(const ValueKey('cali_timer_start_btn'));
        await tester.scrollUntilVisible(
          startTimerBtn,
          160,
          scrollable: find
              .descendant(
                of: find.byKey(const ValueKey('cali_timer_setup_scroll')),
                matching: find.byType(Scrollable),
              )
              .first,
        );
        await tester.tap(startTimerBtn);
        for (var i = 0; i < 6; i++) {
          await tester.pump(const Duration(seconds: 1));
        }
        expect(
          find.byKey(const ValueKey('emom_done_round_btn')),
          findsOneWidget,
        );
        await tester.tap(find.text('Kết thúc'));
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.text('Xong'), findsOneWidget);
        await tester.tap(find.text('Xong'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));

        // 2. Khu vực Nhóm cơ: chọn tạ Street-Lifting +10kg
        final weight10Chip = find.byKey(const ValueKey('street_lifting_weight_10'));
        await tester.scrollUntilVisible(
          weight10Chip,
          140,
          scrollable: overviewScrollable,
        );
        await tester.pump(const Duration(milliseconds: 100));
        expect(find.text('Nhóm cơ'), findsOneWidget);
        await tester.tap(weight10Chip);
        await tester.pump(const Duration(milliseconds: 150));

        // 3. Khu vực Kỹ năng tách riêng: kiểm tra Skill Tĩnh (Planche) & đánh dấu đạt
        final skillSection = find.byKey(const ValueKey('workout_skill_section'));
        await tester.scrollUntilVisible(
          skillSection,
          200,
          scrollable: overviewScrollable,
        );
        expect(find.text('Kỹ năng'), findsWidgets);

        final plancheCard =
            find.byKey(const ValueKey('cali_skill_card_planche'));
        await tester.scrollUntilVisible(
          plancheCard,
          160,
          scrollable: overviewScrollable,
        );
        await tester.pump(const Duration(milliseconds: 100));
        await tester.tap(plancheCard);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));

        expect(find.byType(CalisthenicsSkillScreen), findsOneWidget);
        expect(find.text('Frog Stand & Planche Lean'), findsOneWidget);
        expect(find.text('Lịch tập 14 ngày lên cấp'), findsOneWidget);

        final unlockBtn = find.text('Đánh dấu đạt').first;
        await tester.ensureVisible(unlockBtn);
        await tester.pump(const Duration(milliseconds: 100));
        await tester.tap(unlockBtn);
        await tester.pump(const Duration(milliseconds: 200));
        expect(
          app.workout.calisthenicsRecords.isUnlocked('planche_1_frog'),
          isTrue,
        );

        await tester.pageBack();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));

        // 4. Chuyển sang "Skill Động" -> hiển thị Swing 180 & Swing 360, Ollie, Geinger
        final dynamicTab = find.byKey(const ValueKey('skill_subtab_dynamic'));
        await tester.scrollUntilVisible(
          dynamicTab,
          -140,
          scrollable: overviewScrollable,
        );
        await tester.pump(const Duration(milliseconds: 100));
        await tester.tap(dynamicTab);
        await tester.pump(const Duration(milliseconds: 200));
        expect(find.text('Swing 180 & Swing 360'), findsOneWidget);

        // 5. Chuyển sang "Bổ trợ Skill" -> kiểm tra danh sách bổ trợ
        final suppTab = find.byKey(const ValueKey('skill_subtab_supp'));
        await tester.tap(suppTab);
        await tester.pump(const Duration(milliseconds: 200));
        expect(find.text('Bổ trợ Planche (Vai & Lực đẩy thẳng tay)'), findsOneWidget);
        expect(find.text('Bổ trợ Front Lever (Xô & Tay thẳng)'), findsOneWidget);

        // 6. Mở Tạo bài tập nhanh & lưu lộ trình mới
        final builderBanner =
            find.byKey(const ValueKey('open_cali_builder_banner'));
        await tester.scrollUntilVisible(
          builderBanner,
          160,
          scrollable: overviewScrollable,
        );
        await tester.pump(const Duration(milliseconds: 100));
        await tester.tap(builderBanner);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));

        expect(find.text('Tạo bài tập nhanh'), findsOneWidget);
        final saveBtn = find.text('Lưu lộ trình');
        await tester.scrollUntilVisible(
          saveBtn,
          200,
          scrollable: find
              .descendant(
                of: find.byKey(const ValueKey('cali_builder_scroll')),
                matching: find.byType(Scrollable),
              )
              .first,
        );
        await tester.tap(saveBtn);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(app.workout.customPlans, isNotEmpty);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'AboutTeamScreen & AboutAppScreen hiển thị đúng tên/vai trò, link Fanpage/Leader và chuyển qua lại giữa 2 màn hình',
      (tester) async {
        final openedUris = <String>[];
        AboutTeamScreen.debugUrlLauncher = (uri) async {
          openedUris.add(uri.toString());
          return true;
        };
        addTearDown(() => AboutTeamScreen.debugUrlLauncher = null);

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            home: const AboutTeamScreen(),
          ),
        );
        await tester.pump(const Duration(milliseconds: 200));

        expect(find.text('Thông tin nhà sáng lập'), findsOneWidget);
        expect(find.text('CLB HUIT CALISTHENICS'), findsOneWidget);
        expect(find.text('Hoàng Xuân Phi Long'), findsOneWidget);
        expect(find.text('Huỳnh Công Tạo'), findsOneWidget);
        expect(find.text('Nguyễn Đăng Khoa'), findsOneWidget);
        expect(find.text('Võ Trí Thức'), findsOneWidget);

        await tester.tap(find.byKey(const ValueKey('about_team_tab_1')));
        await tester.pump(const Duration(milliseconds: 200));
        expect(find.text('Nhóm trưởng & Chủ nhiệm CLB'), findsOneWidget);
        expect(
          find.text('Tập thể Team & CLB HUIT Calisthenics'),
          findsOneWidget,
        );

        await tester.tap(find.byKey(const ValueKey('about_team_tab_2')));
        await tester.pump(const Duration(milliseconds: 200));
        await tester.tap(find.byKey(const ValueKey('open_club_fanpage_btn')));
        await tester.tap(find.byKey(const ValueKey('open_leader_profile_btn')));
        await tester.pump();
        expect(openedUris, [
          kClubFanpageUrl,
          kLeaderProfileUrl,
        ]);

        // Mở sang AboutAppScreen qua liên kết chéo và kiểm tra 2 tab
        final toAppBtn = find.byKey(const ValueKey('about_team_to_app_btn'));
        await tester.ensureVisible(toAppBtn);
        await tester.tap(toAppBtn);
        await tester.pumpAndSettle();

        expect(find.byType(AboutAppScreen), findsOneWidget);
        expect(find.text('HealthFlow dùng để làm gì?'), findsOneWidget);

        await tester.tap(find.byKey(const ValueKey('about_app_tab_1')));
        await tester.pump(const Duration(milliseconds: 200));
        expect(find.text('Thiết lập hồ sơ & mục tiêu cá nhân'), findsOneWidget);

        // Chuyển ngược về AboutTeamScreen qua liên kết chéo
        final toTeamBtn = find.byKey(const ValueKey('about_app_to_team_btn'));
        await tester.ensureVisible(toTeamBtn);
        await tester.tap(toTeamBtn);
        await tester.pumpAndSettle();

        expect(find.byType(AboutTeamScreen), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
