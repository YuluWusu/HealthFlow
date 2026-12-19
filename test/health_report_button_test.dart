import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:healthcare/data/account_store.dart';
import 'package:healthcare/data/app_scope.dart';
import 'package:healthcare/data/auth_repository.dart';
import 'package:healthcare/data/auth_scope.dart';
import 'package:healthcare/data/health_repository.dart';
import 'package:healthcare/data/health_store.dart';
import 'package:healthcare/data/nutrition_repository.dart';
import 'package:healthcare/models/health_metric.dart';
import 'package:healthcare/screens/health_screen.dart';

/// Nút «Báo cáo cho bác sĩ (PDF)» trên thanh tiêu đề màn Sức khỏe phải mở
/// được bảng chọn tháng. Test không bấm «Xuất PDF» vì bước đó gọi plugin
/// chia sẻ tệp của hệ điều hành.
void main() {
  const reportTooltip = 'Báo cáo cho bác sĩ (PDF)';

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    AuthRepository.simulatedLatency = Duration.zero;
  });

  tearDown(() {
    AuthRepository.simulatedLatency = const Duration(milliseconds: 450);
  });

  /// Đăng nhập tài khoản mẫu và mở màn Sức khỏe có đúng 1 lần ghi trong tháng này.
  Future<void> openHealthScreen(WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final auth = AuthRepository();
    await tester.runAsync(() => auth.login(
          email: InMemoryAccountStore.demoEmail,
          password: InMemoryAccountStore.demoPassword,
        ));

    final health = HealthRepository(store: InMemoryHealthStore());
    await health.addAll(InMemoryHealthStore.seedFor(auth.currentUser!.id));
    await health.addMetric(HealthMetric(
      id: 'h1',
      userId: auth.currentUser!.id,
      type: HealthMetricType.heartRate,
      value: 72,
      recordedAt: DateTime.now(),
    ));

    await tester.pumpWidget(
      AuthScope(
        repository: auth,
        child: AppScope(
          data: AppData(health: health, nutrition: NutritionRepository()),
          child: const MaterialApp(home: HealthScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Finder exportButton({required bool enabled}) => find.ancestor(
        of: find.text('Xuất PDF'),
        matching: find.byWidgetPredicate(
          (w) => w is FilledButton && (w.onPressed != null) == enabled,
        ),
      );

  testWidgets('Mở biểu đồ và không suy diễn khi thiếu dữ liệu', (tester) async {
    await openHealthScreen(tester);
    expect(find.textContaining('Tạo dữ liệu mẫu'), findsNothing);
    final button = find.text('Xem biểu đồ tương quan');
    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(find.text('Tương quan trong 60 ngày'), findsOneWidget);
    expect(find.textContaining('Cần thêm 7 ngày'), findsNWidgets(3));
    expect(find.text('Xem ví dụ'), findsNothing);
    expect(find.textContaining('r = '), findsNothing);
  });

  testWidgets('thanh tiêu đề có nút báo cáo PDF', (tester) async {
    await openHealthScreen(tester);

    expect(find.byTooltip(reportTooltip), findsOneWidget);
  });

  testWidgets('bấm nút thì mở bảng chọn tháng của tháng hiện tại', (
    tester,
  ) async {
    await openHealthScreen(tester);

    await tester.tap(find.byTooltip(reportTooltip));
    await tester.pumpAndSettle();

    final now = DateTime.now();
    expect(find.text('Báo cáo cho bác sĩ'), findsOneWidget);
    expect(find.text('Tháng ${now.month}/${now.year}'), findsOneWidget);
    expect(find.text('Có 1 lần ghi trong tháng này.'), findsOneWidget);
    expect(exportButton(enabled: true), findsOneWidget);

    // Đang ở tháng hiện tại nên không cho sang tháng sau.
    final nextMonthButton = find.ancestor(
      of: find.byTooltip('Tháng sau'),
      matching: find.byType(IconButton),
    );
    expect(tester.widget<IconButton>(nextMonthButton).onPressed, isNull);
  });

  testWidgets('tháng không có lần ghi nào thì khóa nút Xuất PDF', (
    tester,
  ) async {
    await openHealthScreen(tester);
    await tester.tap(find.byTooltip(reportTooltip));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Tháng trước'));
    await tester.pumpAndSettle();

    expect(find.text('Tháng này chưa có lần ghi nào để xuất.'), findsOneWidget);
    expect(exportButton(enabled: false), findsOneWidget);
    expect(exportButton(enabled: true), findsNothing);
  });
}
