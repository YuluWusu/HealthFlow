import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:healthcare/data/account_store.dart';
import 'package:healthcare/data/app_scope.dart';
import 'package:healthcare/data/auth_repository.dart';
import 'package:healthcare/data/auth_scope.dart';
import 'package:healthcare/screens/bep_xanh_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    AuthRepository.simulatedLatency = Duration.zero;
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  tearDown(() {
    AuthRepository.simulatedLatency = const Duration(milliseconds: 450);
  });

  testWidgets(
    'Bếp Xanh tích hợp HealthFlow: tạo thực đơn 7 ngày, gợi ý từ Tủ lạnh & ghi thẳng Calo vào Nhật ký Dinh dưỡng',
    (tester) async {
      tester.view.physicalSize = const Size(480, 960);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final auth = AuthRepository();
      await auth.login(
        email: InMemoryAccountStore.demoEmail,
        password: InMemoryAccountStore.demoPassword,
      );
      final appData = AppData();
      await appData.nutrition.loadDay(
        userId: auth.currentUser!.id,
        calorieGoal: 2000,
      );

      await tester.pumpWidget(
        AuthScope(
          repository: auth,
          child: AppScope(
            data: appData,
            child: const MaterialApp(
              home: BepXanhScreen(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Bếp Xanh — Gợi ý thực đơn 🌿'), findsOneWidget);
      expect(find.text('Thực đơn 7 ngày'), findsOneWidget);

      // 1. Bấm tự tạo thực đơn 7 ngày -> có tổng kcal & chi phí ngày T2.
      await tester.tap(find.text('Tự tạo thực đơn 7 ngày'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Tổng T2:'), findsOneWidget);

      // 2. Chuyển sang tab Tủ lạnh -> chọn nhanh nguyên liệu "+ Trứng" -> gợi ý món nấu ngay.
      await tester.tap(find.text('Tủ lạnh'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('+ Trứng'));
      await tester.pumpAndSettle();
      expect(find.text('Bánh mì trứng'), findsWidgets);

      // 3. Mở chi tiết món "Bánh mì trứng" (360 kcal) và ghi thẳng vào Nhật ký hôm nay.
      final beforeCalories = appData.nutrition.summary.calories;
      await tester.tap(find.text('Bánh mì trứng').first);
      await tester.pumpAndSettle();

      final logBtn = find.textContaining('Ghi vào Nhật ký hôm nay (+360 kcal)');
      expect(logBtn, findsOneWidget);
      await tester.tap(logBtn);
      await tester.pumpAndSettle();

      expect(appData.nutrition.summary.calories, beforeCalories + 360);
    },
  );
}
