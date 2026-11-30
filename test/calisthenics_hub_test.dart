import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:healthcare/data/account_store.dart';
import 'package:healthcare/data/app_scope.dart';
import 'package:healthcare/data/auth_repository.dart';
import 'package:healthcare/data/auth_scope.dart';
import 'package:healthcare/data/calisthenics_catalog.dart';
import 'package:healthcare/data/workout_repository.dart';
import 'package:healthcare/models/calisthenics_models.dart';
import 'package:healthcare/screens/calisthenics_skill_screen.dart';
import 'package:healthcare/screens/calisthenics_timer_screen.dart';
import 'package:healthcare/screens/workout_screen.dart';
import 'package:healthcare/theme/app_theme.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    AuthRepository.simulatedLatency = Duration.zero;
  });

  group('Calisthenics Models, Catalog & Repository', () {
    test('kho bài tập mở rộng chứa đầy đủ các skill & biến thể Calisthenics', () {
      final repo = WorkoutRepository();
      expect(repo.exerciseCatalog.length, greaterThanOrEqualTo(75));

      final ids = {for (final e in repo.exerciseCatalog) e.id};
      expect(ids, containsAll(<String>[
        'diamond_pushup',
        'archer_pushup',
        'pseudo_planche_pushup',
        'strict_pullup',
        'bar_muscle_up',
        'tuck_planche',
        'full_planche',
        'tuck_front_lever',
        'full_front_lever',
        'freestanding_handstand',
        'handstand_pushup',
        'lsit_hold',
        'dragon_flag',
        'pistol_squat',
      ]));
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

      // Mức thấp hơn với onlyIfGreater = true sẽ không ghi đè kỷ lục cũ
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

      for (final step in CalisthenicsCatalog.skillTrees.first.steps) {
        await repo.toggleSkillStepUnlocked('u_cali', step.id);
      }
      expect(
        repo.calisthenicsRecords
            .unlockedCountForTree(CalisthenicsCatalog.skillTrees.first),
        5,
      );
      expect(repo.streetRank.level, greaterThanOrEqualTo(2));

      // Encode -> Decode bảo toàn 100%
      final decoded =
          CalisthenicsRecords.decode(repo.calisthenicsRecords.encode());
      expect(decoded.valueOf('pullup', isHold: false), 18);
      expect(decoded.valueOf('planche', isHold: true), 12);
      expect(decoded.unlockedSteps.length, 5);
    });
  });

  group('Giao diện Bài tập sáng & gộp thống nhất', () {
    testWidgets(
      'WorkoutScreen hiển thị tiêu đề Bài tập, Bấm giờ tập, gộp Nhóm cơ - Kỹ năng - Sức bền và Tạo nhanh mượt',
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
        expect(find.text('Nhóm cơ & Kỹ năng'), findsOneWidget);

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
        // Qua 6 giây chuẩn bị vào hiệp EMOM đầu tiên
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

        // 2. Chọn bộ lọc "Sức bền" -> gộp bài sức bền ngay trong cùng danh sách
        final filterListFinder =
            find.byKey(const ValueKey('workout_filter_scroll'));
        await tester.scrollUntilVisible(
          filterListFinder,
          120,
          scrollable: overviewScrollable,
        );
        await tester.pump(const Duration(milliseconds: 100));

        final filterScrollable = find
            .descendant(
              of: filterListFinder,
              matching: find.byType(Scrollable),
            )
            .first;

        // Mở trước bộ lọc "Kỹ năng" (bên trái "Sức bền") rồi sang "Sức bền"
        final skillChip = find.byKey(const ValueKey('workout_filter_Kỹ năng'));
        await tester.scrollUntilVisible(
          skillChip,
          100,
          scrollable: filterScrollable,
        );
        await tester.pump(const Duration(milliseconds: 100));
        await tester.tap(skillChip);
        await tester.pump(const Duration(milliseconds: 200));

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
        expect(find.text('Frog Stand (Thế Ếch)'), findsOneWidget);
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

        // 3. Chuyển sang bộ lọc "Sức bền" ngay kế bên
        final enduranceChip =
            find.byKey(const ValueKey('workout_filter_Sức bền'));
        await tester.scrollUntilVisible(
          enduranceChip,
          100,
          scrollable: filterScrollable,
        );
        await tester.pump(const Duration(milliseconds: 100));
        await tester.tap(enduranceChip);
        await tester.pump(const Duration(milliseconds: 200));
        expect(find.text('Hít đất & Kéo xà sức bền'), findsOneWidget);

        // 4. Mở Tạo bài tập nhanh & lưu lộ trình mới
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
  });
}
