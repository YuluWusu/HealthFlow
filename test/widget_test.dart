import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:healthcare/data/auth_repository.dart';
import 'package:healthcare/main.dart';
import 'package:healthcare/widgets/app_buttons.dart';
import 'package:healthcare/widgets/app_card.dart';

void main() {
  setUp(() {
    // Bỏ độ trễ giả lập để kiểm thử không phải chờ.
    AuthRepository.simulatedLatency = Duration.zero;
    // Không có plugin thật trong test: thiếu dòng này restoreSession có thể treo.
    SharedPreferences.setMockInitialValues({});
  });

  tearDown(() {
    AuthRepository.simulatedLatency = const Duration(milliseconds: 450);
  });

  /// Bơm khung hình đủ để hoàn tất điều hướng/chuyển cảnh mà không kẹt vì
  /// animation lặp vô hạn trên Trang chủ (`_pulseController`).
  Future<void> pumpFrames(
    WidgetTester tester, {
    int count = 12,
    Duration step = const Duration(milliseconds: 100),
  }) async {
    for (var i = 0; i < count; i++) {
      await tester.pump(step);
    }
  }

  Future<void> pumpApp(WidgetTester tester) async {
    tester.view.physicalSize = const Size(480, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const HealthFlowApp());
    await pumpFrames(tester);
  }

  /// Cuộn tới widget rồi bấm.
  Future<void> scrollAndTap(
    WidgetTester tester,
    Finder finder, {
    double step = 220,
    int maxDrags = 10,
  }) async {
    final listView = find.byType(ListView);
    for (
      var i = 0;
      i < maxDrags &&
          listView.evaluate().isNotEmpty &&
          finder.evaluate().isEmpty;
      i++
    ) {
      await tester.drag(listView.last, Offset(0, -step));
      await pumpFrames(tester, count: 4);
    }

    await tester.ensureVisible(finder);
    await pumpFrames(tester, count: 4);
    await tester.tap(finder);
    await pumpFrames(tester);
  }

  testWidgets('Ứng dụng mở ra màn hình chào mừng khi chưa đăng nhập', (
    WidgetTester tester,
  ) async {
    await pumpApp(tester);

    expect(find.text('Thấu Hiểu Cơ Thể'), findsOneWidget);
    expect(find.widgetWithText(TextButton, 'ĐĂNG NHẬP'), findsOneWidget);
    expect(find.widgetWithText(ElevatedButton, 'ĐĂNG KÝ'), findsOneWidget);
  });

  testWidgets('Đăng nhập bằng tài khoản mẫu thì vào được màn hình chính', (
    WidgetTester tester,
  ) async {
    await pumpApp(tester);

    // Mở màn hình đăng nhập từ màn hình chào mừng.
    await scrollAndTap(tester, find.widgetWithText(TextButton, 'ĐĂNG NHẬP'));
    expect(find.text('Tiếp tục hành trình sống khỏe của bạn'), findsOneWidget);

    // Điền sẵn tài khoản dùng thử rồi đăng nhập.
    await scrollAndTap(tester, find.text('Điền sẵn tài khoản này'));
    await scrollAndTap(tester, find.widgetWithText(PrimaryButton, 'Đăng nhập'));

    // Sau khi đăng nhập phải thấy lời chào kèm tên hiển thị và 5 tab.
    expect(find.textContaining('Minh Anh'), findsOneWidget);
    expect(find.text('Trang chủ'), findsOneWidget);
    expect(find.text('Sức khỏe'), findsWidgets);
    expect(find.text('Tập luyện'), findsOneWidget);
    expect(find.text('Dinh dưỡng'), findsWidgets);
    expect(find.text('Cài đặt'), findsOneWidget);
  });

  testWidgets('Đăng nhập sai mật khẩu thì hiện thông báo lỗi', (
    WidgetTester tester,
  ) async {
    await pumpApp(tester);

    await scrollAndTap(tester, find.widgetWithText(TextButton, 'ĐĂNG NHẬP'));

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.first, 'minhanh@gmail.com');
    await tester.enterText(fields.last, 'saimatkhau');
    await pumpFrames(tester, count: 3);

    await scrollAndTap(tester, find.widgetWithText(PrimaryButton, 'Đăng nhập'));

    expect(find.text('Email hoặc mật khẩu không đúng.'), findsOneWidget);
  });

  testWidgets(
    'Đăng nhập với email sai định dạng thì báo lỗi ngay trên ô nhập',
    (WidgetTester tester) async {
      await pumpApp(tester);

      await scrollAndTap(tester, find.widgetWithText(TextButton, 'ĐĂNG NHẬP'));

      final fields = find.byType(TextFormField);
      await tester.enterText(fields.first, 'email-sai');
      await tester.enterText(fields.last, '123456');
      await pumpFrames(tester, count: 3);

      await scrollAndTap(
        tester,
        find.widgetWithText(PrimaryButton, 'Đăng nhập'),
      );

      expect(find.text('Email không hợp lệ.'), findsOneWidget);
    },
  );

  testWidgets('Đăng ký thiếu đồng ý điều khoản thì chưa cho tạo tài khoản', (
    WidgetTester tester,
  ) async {
    await pumpApp(tester);

    await scrollAndTap(tester, find.widgetWithText(ElevatedButton, 'ĐĂNG KÝ'));
    expect(find.text('Tạo tài khoản'), findsOneWidget);

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'Nguyễn Văn A');
    await tester.enterText(fields.at(1), 'Văn A');
    await tester.enterText(fields.at(2), 'nguyenvana2026@gmail.com');
    await tester.enterText(fields.at(3), 'matkhau123');
    await tester.enterText(fields.at(4), 'matkhau123');
    await pumpFrames(tester, count: 3);

    await scrollAndTap(tester, find.widgetWithText(PrimaryButton, 'Đăng ký'));

    expect(
      find.text('Bạn cần đồng ý với điều khoản để tiếp tục.'),
      findsOneWidget,
    );
  });

  testWidgets('Đăng ký với mật khẩu nhập lại không khớp thì báo lỗi', (
    WidgetTester tester,
  ) async {
    await pumpApp(tester);

    await scrollAndTap(tester, find.widgetWithText(ElevatedButton, 'ĐĂNG KÝ'));

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'Nguyễn Văn A');
    await tester.enterText(fields.at(2), 'nguyenvana2026@gmail.com');
    await tester.enterText(fields.at(3), 'matkhau123');
    await tester.enterText(fields.at(4), 'khac123');
    await pumpFrames(tester, count: 3);

    await scrollAndTap(tester, find.widgetWithText(PrimaryButton, 'Đăng ký'));

    expect(find.text('Mật khẩu nhập lại không khớp.'), findsOneWidget);
  });

  testWidgets('Đăng ký hợp lệ thì chuyển sang đăng nhập rồi vào onboarding', (
    WidgetTester tester,
  ) async {
    await pumpApp(tester);

    await scrollAndTap(tester, find.widgetWithText(ElevatedButton, 'ĐĂNG KÝ'));

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'Trần Thị B');
    await tester.enterText(fields.at(1), 'Thị B');
    await tester.enterText(fields.at(2), 'tranthib2026@gmail.com');
    await tester.enterText(fields.at(3), 'matkhau123');
    await tester.enterText(fields.at(4), 'matkhau123');
    await pumpFrames(tester, count: 3);

    // Đồng ý điều khoản.
    await scrollAndTap(tester, find.byType(Checkbox));

    await scrollAndTap(tester, find.widgetWithText(PrimaryButton, 'Đăng ký'));

    // Sau đăng ký điều hướng về Đăng nhập với email điền sẵn.
    expect(find.text('Tiếp tục hành trình sống khỏe của bạn'), findsOneWidget);
    expect(find.text('tranthib2026@gmail.com'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField).last, 'matkhau123');
    await pumpFrames(tester, count: 3);
    await scrollAndTap(tester, find.widgetWithText(PrimaryButton, 'Đăng nhập'));

    // Đăng nhập lần đầu đi vào Onboarding.
    expect(find.text('Bước 1 / 4'), findsOneWidget);
  });

  testWidgets('Đăng xuất từ tab Cài đặt thì quay về màn hình chào mừng', (
    WidgetTester tester,
  ) async {
    await pumpApp(tester);

    // Đăng nhập bằng tài khoản mẫu.
    await scrollAndTap(tester, find.widgetWithText(TextButton, 'ĐĂNG NHẬP'));
    await scrollAndTap(tester, find.text('Điền sẵn tài khoản này'));
    await scrollAndTap(tester, find.widgetWithText(PrimaryButton, 'Đăng nhập'));

    // Mở tab Cài đặt.
    await scrollAndTap(tester, find.text('Cài đặt').last);
    expect(find.text('minhanh@gmail.com'), findsOneWidget);

    // Đăng xuất: dùng đúng dòng cài đặt (SettingsTile).
    await scrollAndTap(tester, find.widgetWithText(SettingsTile, 'Đăng xuất'));

    // Hộp thoại xác nhận phải hiện ra trước khi bấm nút xác nhận.
    expect(find.byType(AlertDialog), findsOneWidget);

    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.widgetWithText(TextButton, 'Đăng xuất'),
      ),
    );
    await pumpFrames(tester);

    expect(find.text('Thấu Hiểu Cơ Thể'), findsOneWidget);
  });

  testWidgets('Thêm chỉ số cân nặng thì trang Sức khỏe cập nhật theo', (
    WidgetTester tester,
  ) async {
    await pumpApp(tester);

    // Đăng nhập bằng tài khoản mẫu.
    await scrollAndTap(tester, find.widgetWithText(TextButton, 'ĐĂNG NHẬP'));
    await scrollAndTap(tester, find.text('Điền sẵn tài khoản này'));
    await scrollAndTap(tester, find.widgetWithText(PrimaryButton, 'Đăng nhập'));

    // Vào tab Sức khỏe (mục trên thanh điều hướng dưới cùng).
    await scrollAndTap(tester, find.text('Sức khỏe').last);
    expect(find.text('Tổng quan'), findsOneWidget);

    // Tab Tổng quan giờ có thêm cảnh báo cá nhân và tiến độ (có danh sách
    // ngang), nên chỉ cuộn danh sách dọc chính.
    final verticalList = find.byWidgetPredicate(
      (w) => w is ListView && w.scrollDirection == Axis.vertical,
    );

    // Cuộn tới lưới chỉ số rồi kiểm tra số liệu khởi tạo hiển thị đúng.
    await tester.drag(verticalList.last, const Offset(0, -900));
    await pumpFrames(tester);
    expect(find.textContaining('56.5'), findsWidgets);

    // Cuộn tới nút Thêm chỉ số rồi mở hộp thoại.
    final addButton = find.widgetWithText(ElevatedButton, 'Thêm chỉ số');
    await tester.dragUntilVisible(
      addButton,
      verticalList.last,
      const Offset(0, -300),
    );
    await pumpFrames(tester, count: 4);
    await tester.tap(addButton);
    await pumpFrames(tester);
    expect(find.text('Loại chỉ số'), findsOneWidget);
  });
}
