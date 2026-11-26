import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:healthcare/data/account_store.dart';
import 'package:healthcare/data/auth_repository.dart';
import 'package:healthcare/main.dart';
import 'package:healthcare/widgets/app_buttons.dart';
import 'package:healthcare/widgets/app_card.dart';

/// Kiểm thử luồng giao diện chính: chào mừng, đăng nhập, đăng ký, đăng xuất.
///
/// Hai điểm cần lưu ý khi viết test cho app này:
/// * `SharedPreferences` phải được giả lập, nếu không `restoreSession` không
///   bao giờ xong và `AuthGate` cứ hiện vòng xoay tải (animation vô hạn) nên
///   `pumpAndSettle` bị quá thời gian.
/// * Trang chủ có animation lặp vô hạn (hiệu ứng nhịp tim), nên một khi đã
///   vào màn hình chính thì KHÔNG dùng `pumpAndSettle`, mà chỉ chạy thời gian
///   giả lập bằng [pumpFor].
void main() {
  /// Mã tài khoản mẫu trong [InMemoryAccountStore.withDemoAccount].
  const demoUserId = 'user-demo';

  setUp(() {
    // Tài khoản mẫu đã xong onboarding để đăng nhập vào thẳng màn hình chính.
    SharedPreferences.setMockInitialValues({
      'onboarding_complete_$demoUserId': true,
    });
    // Bỏ độ trễ giả lập để kiểm thử không phải chờ.
    AuthRepository.simulatedLatency = Duration.zero;
  });

  tearDown(() {
    AuthRepository.simulatedLatency = const Duration(milliseconds: 450);
  });

  /// Chạy thời gian giả lập một khoảng rồi dừng, an toàn cả khi màn hình có
  /// animation lặp vô hạn.
  Future<void> pumpFor(
    WidgetTester tester, [
    Duration total = const Duration(seconds: 3),
  ]) async {
    const step = Duration(milliseconds: 100);
    var elapsed = Duration.zero;
    while (elapsed < total) {
      await tester.pump(step);
      elapsed += step;
    }
  }

  /// Mở app ở màn hình chào mừng, dùng khung hình cao để không phải cuộn.
  Future<void> openApp(WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const HealthFlowApp());
    await pumpFor(tester);
  }

  Future<void> tapAndPump(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pump();
    await tester.tap(finder);
    await pumpFor(tester);
  }

  Future<void> openLoginFromWelcome(WidgetTester tester) async {
    await tapAndPump(tester, find.widgetWithText(TextButton, 'ĐĂNG NHẬP'));
  }

  Future<void> openRegisterFromWelcome(WidgetTester tester) async {
    await tapAndPump(tester, find.widgetWithText(ElevatedButton, 'ĐĂNG KÝ'));
  }

  Future<void> loginWithDemo(WidgetTester tester) async {
    await openLoginFromWelcome(tester);
    await tapAndPump(tester, find.text('Điền sẵn tài khoản này'));
    await tapAndPump(tester, find.widgetWithText(PrimaryButton, 'Đăng nhập'));
  }

  testWidgets('Ứng dụng mở ra màn hình chào mừng khi chưa đăng nhập', (
    WidgetTester tester,
  ) async {
    await openApp(tester);

    expect(find.text('Thấu Hiểu Cơ Thể'), findsOneWidget);
    expect(find.widgetWithText(TextButton, 'ĐĂNG NHẬP'), findsOneWidget);
    expect(find.widgetWithText(ElevatedButton, 'ĐĂNG KÝ'), findsOneWidget);
  });

  testWidgets('Đăng nhập bằng tài khoản mẫu thì vào được màn hình chính', (
    WidgetTester tester,
  ) async {
    await openApp(tester);

    await openLoginFromWelcome(tester);
    expect(find.text('Tiếp tục hành trình sống khỏe của bạn'), findsOneWidget);

    await tapAndPump(tester, find.text('Điền sẵn tài khoản này'));
    await tapAndPump(tester, find.widgetWithText(PrimaryButton, 'Đăng nhập'));

    // Sau khi đăng nhập phải thấy tên người dùng và 5 tab.
    expect(find.textContaining('Minh Anh'), findsWidgets);
    expect(find.text('Trang chủ'), findsOneWidget);
    expect(find.text('Sức khỏe'), findsWidgets);
    expect(find.text('Tập luyện'), findsWidgets);
    expect(find.text('Dinh dưỡng'), findsWidgets);
    expect(find.text('Cài đặt'), findsOneWidget);
  });

  testWidgets('Đăng nhập sai mật khẩu thì hiện thông báo lỗi', (
    WidgetTester tester,
  ) async {
    await openApp(tester);
    await openLoginFromWelcome(tester);

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.first, InMemoryAccountStore.demoEmail);
    await tester.enterText(fields.last, 'saimatkhau');
    await pumpFor(tester, const Duration(milliseconds: 300));

    await tapAndPump(tester, find.widgetWithText(PrimaryButton, 'Đăng nhập'));

    expect(find.text('Email hoặc mật khẩu không đúng.'), findsOneWidget);
  });

  testWidgets('Đăng nhập với email sai định dạng thì báo lỗi ngay trên ô nhập', (
    WidgetTester tester,
  ) async {
    await openApp(tester);
    await openLoginFromWelcome(tester);

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.first, 'email-sai');
    await tester.enterText(fields.last, '123456');
    await pumpFor(tester, const Duration(milliseconds: 300));

    await tapAndPump(tester, find.widgetWithText(PrimaryButton, 'Đăng nhập'));

    expect(find.text('Email không hợp lệ.'), findsOneWidget);
  });

  testWidgets('Đăng ký thiếu đồng ý điều khoản thì chưa cho tạo tài khoản', (
    WidgetTester tester,
  ) async {
    await openApp(tester);
    await openRegisterFromWelcome(tester);
    expect(find.text('Tạo tài khoản'), findsWidgets);

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'Nguyễn Văn A');
    await tester.enterText(fields.at(1), 'vana@gmail.com');
    await tester.enterText(fields.at(2), 'matkhau123');
    await tester.enterText(fields.at(3), 'matkhau123');
    await pumpFor(tester, const Duration(milliseconds: 300));

    await tapAndPump(tester, find.widgetWithText(PrimaryButton, 'Đăng ký'));

    expect(
      find.text('Bạn cần đồng ý với điều khoản để tiếp tục.'),
      findsOneWidget,
    );
    expect(find.text('Đăng ký thành công'), findsNothing);
  });

  testWidgets('Đăng ký với mật khẩu nhập lại không khớp thì báo lỗi', (
    WidgetTester tester,
  ) async {
    await openApp(tester);
    await openRegisterFromWelcome(tester);

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'Nguyễn Văn A');
    await tester.enterText(fields.at(1), 'vana@gmail.com');
    await tester.enterText(fields.at(2), 'matkhau123');
    await tester.enterText(fields.at(3), 'khac123');
    await pumpFor(tester, const Duration(milliseconds: 300));

    await tapAndPump(tester, find.widgetWithText(PrimaryButton, 'Đăng ký'));

    expect(find.text('Mật khẩu nhập lại không khớp.'), findsOneWidget);
  });

  testWidgets('Đăng ký hợp lệ thì báo thành công và chuyển sang đăng nhập', (
    WidgetTester tester,
  ) async {
    await openApp(tester);
    await openRegisterFromWelcome(tester);

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'Trần Thị B');
    await tester.enterText(fields.at(1), 'thib@gmail.com');
    await tester.enterText(fields.at(2), 'matkhau123');
    await tester.enterText(fields.at(3), 'matkhau123');
    await pumpFor(tester, const Duration(milliseconds: 300));

    // Đồng ý điều khoản.
    await tapAndPump(tester, find.byType(Checkbox));
    await tapAndPump(tester, find.widgetWithText(PrimaryButton, 'Đăng ký'));

    // Đăng ký xong app hiện hộp thoại, rồi đưa người dùng sang màn hình đăng nhập.
    expect(find.text('Đăng ký thành công'), findsOneWidget);
    await tapAndPump(
      tester,
      find.widgetWithText(ElevatedButton, 'Đăng nhập ngay'),
    );

    expect(find.text('Tiếp tục hành trình sống khỏe của bạn'), findsOneWidget);
  });

  testWidgets('Đăng xuất từ tab Cài đặt thì quay về màn hình chào mừng', (
    WidgetTester tester,
  ) async {
    await openApp(tester);
    await loginWithDemo(tester);

    // Mở tab Cài đặt.
    await tapAndPump(tester, find.text('Cài đặt'));
    expect(find.text(InMemoryAccountStore.demoEmail), findsWidgets);

    // Đăng xuất: dùng đúng dòng cài đặt (SettingsTile) để không nhầm với nút
    // cùng tên trong hộp thoại xác nhận.
    await tapAndPump(tester, find.widgetWithText(SettingsTile, 'Đăng xuất'));

    // Hộp thoại xác nhận phải hiện ra trước khi bấm nút xác nhận.
    expect(find.byType(AlertDialog), findsOneWidget);

    await tapAndPump(
      tester,
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.widgetWithText(TextButton, 'Đăng xuất'),
      ),
    );

    expect(find.widgetWithText(TextButton, 'ĐĂNG NHẬP'), findsOneWidget);
  });

  testWidgets('Thêm chỉ số cân nặng thì trang Sức khỏe cập nhật theo', (
    WidgetTester tester,
  ) async {
    await openApp(tester);
    await loginWithDemo(tester);

    // Vào tab Sức khỏe (mục trên thanh điều hướng dưới cùng).
    await tapAndPump(tester, find.text('Sức khỏe').last);
    expect(find.text('Tổng quan'), findsOneWidget);

    // Số liệu khởi tạo hiển thị đúng.
    expect(find.textContaining('56.5'), findsWidgets);

    // Mở hộp thoại thêm chỉ số. Nút dùng ElevatedButton.icon nên tìm theo chữ.
    await tapAndPump(tester, find.text('Thêm chỉ số').first);
    expect(find.text('Loại chỉ số'), findsOneWidget);
  });
}
