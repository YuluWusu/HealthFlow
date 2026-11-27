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
import 'package:healthcare/widgets/error_banner.dart';

/// Test form «Thêm chỉ số»: nhập sai thì phải báo lỗi ngay trong hộp thoại và
/// KHÔNG được lưu. Chỉ kiểm các trường hợp lỗi nên không chạm vào âm thanh
/// (tiếng tap chỉ phát khi dữ liệu hợp lệ).
void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    AuthRepository.simulatedLatency = Duration.zero;
  });

  tearDown(() {
    AuthRepository.simulatedLatency = const Duration(milliseconds: 450);
  });

  /// Đăng nhập tài khoản mẫu, mở màn Sức khỏe rồi mở hộp thoại thêm chỉ số.
  Future<HealthRepository> openAddDialog(WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final auth = AuthRepository();
    await tester.runAsync(
      () => auth.login(
        email: InMemoryAccountStore.demoEmail,
        password: InMemoryAccountStore.demoPassword,
      ),
    );
    final user = auth.currentUser!;

    // Có sẵn 1 bản ghi để repository thoát trạng thái đang tải.
    final health = HealthRepository(store: InMemoryHealthStore());
    await health.addMetric(
      HealthMetric(
        id: 'h1',
        userId: user.id,
        type: HealthMetricType.heartRate,
        value: 72,
        recordedAt: DateTime.now(),
      ),
    );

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

    await tester.ensureVisible(find.text('Thêm chỉ số').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Thêm chỉ số').first);
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    return health;
  }

  Finder dialogFields() => find.descendant(
    of: find.byType(AlertDialog),
    matching: find.byType(TextField),
  );

  Future<void> chooseType(WidgetTester tester, String label) async {
    await tester.tap(find.byType(DropdownButtonFormField<HealthMetricType>));
    await tester.pumpAndSettle();
    // Danh sách thả xuống có 2 bản của mỗi mục (một bản ẩn trong nút đóng, một
    // bản trong menu mở). Bản cuối là bản bấm được; tắt cảnh báo hit-test vì
    // finder có thể khớp bản ẩn dù cú bấm vẫn trúng mục trong menu.
    await tester.tap(
      find.widgetWithText(DropdownMenuItem<HealthMetricType>, label).last,
      warnIfMissed: false,
    );
    await tester.pumpAndSettle();
  }

  Future<void> pressSave(WidgetTester tester) async {
    await tester.tap(find.text('Lưu'));
    await tester.pumpAndSettle();
  }

  int weightCount(HealthRepository health) =>
      health.metrics.where((m) => m.type == HealthMetricType.weight).length;

  testWidgets('cân nặng ngoài khoảng thì báo lỗi, giữ hộp thoại, không lưu', (
    tester,
  ) async {
    final health = await openAddDialog(tester);
    final before = weightCount(health);

    await tester.enterText(dialogFields().first, '500');
    await pressSave(tester);

    expect(find.byType(AlertDialog), findsOneWidget);
    expect(find.byType(ErrorBanner), findsOneWidget);
    expect(
      find.text('Cân nặng cần nằm trong khoảng 20–300 kg.'),
      findsOneWidget,
    );
    expect(weightCount(health), before);
  });

  testWidgets('để trống giá trị thì yêu cầu nhập', (tester) async {
    final health = await openAddDialog(tester);
    final before = weightCount(health);

    await pressSave(tester);

    expect(find.text('Vui lòng nhập Cân nặng hợp lệ.'), findsOneWidget);
    expect(weightCount(health), before);
  });

  testWidgets('huyết áp trên không lớn hơn huyết áp dưới thì báo lỗi', (
    tester,
  ) async {
    final health = await openAddDialog(tester);
    await chooseType(tester, 'Huyết áp');

    // Hai ô đầu của hộp thoại: huyết áp trên rồi huyết áp dưới.
    await tester.enterText(dialogFields().at(0), '80');
    await tester.enterText(dialogFields().at(1), '90');
    await pressSave(tester);

    expect(
      find.text('Huyết áp trên phải lớn hơn huyết áp dưới.'),
      findsOneWidget,
    );
    expect(
      health.metrics.where((m) => m.type == HealthMetricType.bloodPressure),
      isEmpty,
    );
  });

  testWidgets('đổi loại chỉ số thì xóa thông báo lỗi cũ', (tester) async {
    await openAddDialog(tester);

    await tester.enterText(dialogFields().first, '500');
    await pressSave(tester);
    expect(find.byType(ErrorBanner), findsOneWidget);

    await chooseType(tester, 'Nhịp tim');

    expect(find.byType(ErrorBanner), findsNothing);
  });
}
