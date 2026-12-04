import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:healthcare/data/account_store.dart';
import 'package:healthcare/data/app_scope.dart';
import 'package:healthcare/data/auth_repository.dart';
import 'package:healthcare/data/auth_scope.dart';
import 'package:healthcare/screens/main_screen.dart';
import 'package:healthcare/services/interactive_tour_service.dart';
import 'package:healthcare/theme/app_theme.dart';
import 'package:healthcare/widgets/app_bottom_nav.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    AuthRepository.simulatedLatency = Duration.zero;
    InteractiveTourService.instance.stopForLogout();
  });

  tearDown(() {
    InteractiveTourService.instance.stopForLogout();
  });

  Future<(AuthRepository, AppData)> setupNewUser(String email) async {
    final store = InMemoryAccountStore();
    final auth = AuthRepository(accountStore: store);
    final app = AppData();
    await auth.register(
      fullName: 'Người Dùng Mới',
      email: email,
      password: 'password123',
      confirmPassword: 'password123',
    );
    await auth.login(email: email, password: 'password123');
    await auth.completeOnboarding();
    return (auth, app);
  }

  testWidgets(
    'Tài khoản mới bắt buộc chạy Hướng dẫn tương tác, chặn chạm sai vùng, hỗ trợ Bỏ qua bước & Hoàn tất',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final (auth, app) = await setupNewUser('newmember@gmail.com');
      final uid = auth.currentUser!.id;
      addTearDown(() {
        app.dispose();
        auth.dispose();
      });

      await tester.pumpWidget(
        AuthScope(
          repository: auth,
          child: AppScope(
            data: app,
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              home: const MainScreen(),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      // Phải tự bật Bước 1 / 6 cho tài khoản mới
      expect(find.byKey(const ValueKey('interactive_tour_overlay')), findsOneWidget);
      expect(find.text('Bước 1 / 6'), findsOneWidget);

      // Chạm vào tab KHÔNG được khoét sáng ("Dinh dưỡng") phải bị chặn, vẫn ở Bước 1 / 6
      final navNutrition = find.descendant(
        of: find.byType(AppBottomNav),
        matching: find.text('Dinh dưỡng'),
      );
      await tester.tap(navNutrition, warnIfMissed: false);
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('Bước 1 / 6'), findsOneWidget);

      // Chạm đúng vào vùng khoét sáng ("Sức khỏe") -> sang Bước 2 / 6
      final navHealth = find.descendant(
        of: find.byType(AppBottomNav),
        matching: find.text('Sức khỏe'),
      );
      await tester.tap(navHealth);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.text('Bước 2 / 6'), findsOneWidget);

      // Bấm "Bỏ qua bước" 4 lần để tới Bước 6 / 6
      for (final expectedStep in [
        'Bước 3 / 6',
        'Bước 4 / 6',
        'Bước 5 / 6',
        'Bước 6 / 6',
      ]) {
        await tester.tap(find.byKey(const ValueKey('tour_skip_step_btn')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));
        expect(find.text(expectedStep), findsOneWidget);
      }

      // Bấm "Bắt đầu sử dụng" ở bước cuối -> tắt overlay & lưu trạng thái done
      await tester.tap(find.byKey(const ValueKey('tour_finish_btn')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      expect(find.byKey(const ValueKey('interactive_tour_overlay')), findsNothing);
      expect(
        await InteractiveTourService.instance.getStatus(uid),
        InteractiveTourService.statusDone,
      );
      // Mở lại app cho cùng tài khoản -> không bắt chạy lại nữa
      final restarted = await InteractiveTourService.instance
          .checkAndStartIfMandatory(userId: uid, isDemoAccount: false);
      expect(restarted, isFalse);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Bấm "Tôi đã biết rồi" tắt ngay hướng dẫn & có thể mở lại từ Cài đặt (cả Dọc & Ngang)',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final (auth, app) = await setupNewUser('skipuser@gmail.com');
      final uid = auth.currentUser!.id;
      addTearDown(() {
        app.dispose();
        auth.dispose();
      });

      await tester.pumpWidget(
        AuthScope(
          repository: auth,
          child: AppScope(
            data: app,
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              home: const MainScreen(),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.text('Bước 1 / 6'), findsOneWidget);

      // Bấm "Tôi đã biết rồi" -> tắt hoàn toàn
      await tester.tap(find.byKey(const ValueKey('tour_skip_all_btn')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byKey(const ValueKey('interactive_tour_overlay')), findsNothing);
      expect(
        await InteractiveTourService.instance.getStatus(uid),
        InteractiveTourService.statusDone,
      );

      // Mở tab Cài đặt -> bấm "Hướng dẫn tương tác" để xem lại từ đầu
      final navSettings = find.descendant(
        of: find.byType(AppBottomNav),
        matching: find.text('Cài đặt'),
      );
      await tester.tap(navSettings);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      final replayTile = find.text('Hướng dẫn tương tác');
      await tester.scrollUntilVisible(
        replayTile,
        240,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(replayTile);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.byKey(const ValueKey('interactive_tour_overlay')), findsOneWidget);
      expect(find.text('Bước 1 / 6'), findsOneWidget);

      // Xoay ngang (844x390) giữa lúc đang hướng dẫn -> không tràn khung hình
      tester.view.physicalSize = const Size(844, 390);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.byKey(const ValueKey('interactive_tour_overlay')), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('tour_skip_all_btn')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.byKey(const ValueKey('interactive_tour_overlay')), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
}
