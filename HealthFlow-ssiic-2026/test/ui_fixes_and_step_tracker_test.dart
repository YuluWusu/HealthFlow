import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:healthcare/data/account_store.dart';
import 'package:healthcare/data/app_scope.dart';
import 'package:healthcare/data/auth_repository.dart';
import 'package:healthcare/data/auth_scope.dart';
import 'package:healthcare/data/health_repository.dart';
import 'package:healthcare/data/health_store.dart';
import 'package:healthcare/screens/breathing_screen.dart';
import 'package:healthcare/screens/health_coach_screen.dart';
import 'package:healthcare/screens/heart_rate_measure_screen.dart';
import 'package:healthcare/screens/home_screen.dart';
import 'package:healthcare/screens/step_tracker_screen.dart';
import 'package:healthcare/theme/app_theme.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    AuthRepository.simulatedLatency = Duration.zero;
  });

  Future<({AuthRepository auth, AppData app})> createLoggedInApp() async {
    final accountStore = InMemoryAccountStore.withDemoAccount();
    final healthStore = InMemoryHealthStore();
    final auth = AuthRepository(
      accountStore: accountStore,
      healthStore: healthStore,
    );
    await auth.login(
      email: InMemoryAccountStore.demoEmail,
      password: InMemoryAccountStore.demoPassword,
    );
    final app = AppData(health: HealthRepository(store: healthStore));
    await app.health.load(auth.currentUser!.id, seedIfEmpty: false);
    return (auth: auth, app: app);
  }

  testWidgets(
    'HomeScreen quick weight update closes dialog cleanly without ErrorWidget',
    (tester) async {
      final ctx = await createLoggedInApp();
      addTearDown(() {
        ctx.auth.dispose();
        ctx.app.dispose();
      });

      await tester.pumpWidget(
        AuthScope(
          repository: ctx.auth,
          child: AppScope(
            data: ctx.app,
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              home: const LeaderThemeScope(child: HomeScreen()),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 500));

      final quickWeightTile = find.byKey(const ValueKey('home_quick_weight_tile'));
      expect(quickWeightTile, findsOneWidget);

      await tester.tap(quickWeightTile);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Ghi nhanh cân nặng'), findsOneWidget);
      await tester.enterText(find.byType(TextField), '64.5');
      await tester.tap(find.text('Lưu'));

      // Pump qua từng khung hình đóng hộp thoại để bắt mọi lỗi dispose sớm.
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 50));
        expect(tester.takeException(), isNull);
        expect(find.byType(ErrorWidget), findsNothing);
      }

      expect(ctx.auth.currentUser!.weightKg, closeTo(64.5, 0.01));
    },
  );

  testWidgets(
    'AppBar titles on HeartRate, HealthCoach, and Breathing screens are white',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final ctx = await createLoggedInApp();
      addTearDown(() {
        ctx.auth.dispose();
        ctx.app.dispose();
      });

      Future<void> checkTitleWhite(Widget screen, String titleText) async {
        await tester.pumpWidget(
          AuthScope(
            repository: ctx.auth,
            child: AppScope(
              data: ctx.app,
              child: MaterialApp(
                theme: AppTheme.lightTheme,
                home: screen,
              ),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 100));

        final titleFinder = find.descendant(
          of: find.byType(AppBar),
          matching: find.text(titleText),
        );
        expect(titleFinder, findsOneWidget);
        final richText = tester.widget<RichText>(
          find
              .descendant(of: titleFinder, matching: find.byType(RichText))
              .first,
        );
        expect(richText.text.style?.color, Colors.white);
      }

      await checkTitleWhite(const HeartRateMeasureScreen(), 'Đo nhịp tim');
      await checkTitleWhite(const HealthCoachScreen(), 'Trợ lý AI sức khỏe');
      await checkTitleWhite(const BreathingScreen(), 'Thở thư giãn');
    },
  );

  testWidgets(
    'HomeScreen opens StepTrackerScreen and records quick steps & walk session',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final ctx = await createLoggedInApp();
      addTearDown(() {
        ctx.auth.dispose();
        ctx.app.dispose();
      });

      await tester.pumpWidget(
        AuthScope(
          repository: ctx.auth,
          child: AppScope(
            data: ctx.app,
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              home: const LeaderThemeScope(child: HomeScreen()),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 500));

      final stepCard = find.byKey(const ValueKey('home_hero_step_tracker_card'));
      expect(stepCard, findsOneWidget);
      expect(
        find.byKey(const ValueKey('home_hero_heart_rate_card')),
        findsOneWidget,
      );

      await tester.ensureVisible(stepCard);
      await tester.pump(const Duration(milliseconds: 200));
      await tester.tap(stepCard);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 450));

      expect(find.byType(StepTrackerScreen), findsOneWidget);
      expect(find.text('Đi bộ & Bước chân'), findsOneWidget);

      final quickAddChip = find.byKey(const ValueKey('quick_step_add_500'));
      await tester.scrollUntilVisible(
        quickAddChip,
        180,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(quickAddChip);
      await tester.pump(const Duration(milliseconds: 300));
      expect(ctx.app.steps.todaySteps, 500);

      final startWalkBtn = find.byKey(const ValueKey('start_walk_session_btn'));
      await tester.scrollUntilVisible(
        startWalkBtn,
        -150,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(startWalkBtn);
      await tester.pump(const Duration(seconds: 12));

      final finishWalkBtn =
          find.byKey(const ValueKey('finish_walk_session_btn'));
      await tester.ensureVisible(finishWalkBtn);
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(finishWalkBtn);
      await tester.pump(const Duration(milliseconds: 300));

      expect(ctx.app.steps.todaySteps, greaterThan(500));
      expect(tester.takeException(), isNull);
    },
  );
}
