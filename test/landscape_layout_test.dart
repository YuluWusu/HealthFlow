import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:healthcare/data/auth_repository.dart';
import 'package:healthcare/main.dart';
import 'package:healthcare/screens/help_support_screen.dart';
import 'package:healthcare/screens/landscape/health_landscape_view.dart';
import 'package:healthcare/screens/landscape/nutrition_landscape_view.dart';
import 'package:healthcare/screens/landscape/workout_landscape_view.dart';
import 'package:healthcare/widgets/adaptive_layout.dart';
import 'package:healthcare/widgets/app_bottom_nav.dart';
import 'package:healthcare/widgets/app_buttons.dart';

void main() {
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
    int count = 10,
    Duration step = const Duration(milliseconds: 100),
  }) async {
    for (var i = 0; i < count; i++) {
      await tester.pump(step);
    }
  }

  Future<void> pumpLandscapeApp(WidgetTester tester) async {
    // Kích thước điện thoại xoay ngang thực tế (844 x 390 dp).
    tester.view.physicalSize = const Size(844, 390);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const HealthFlowApp());
    await pumpFrames(tester);
  }

  testWidgets(
    'Màn chào mừng, Đăng nhập, Quên mật khẩu & Đăng ký hiển thị 2 cột không tràn khi xoay ngang',
    (tester) async {
      await pumpLandscapeApp(tester);

      expect(find.text('Thấu Hiểu Cơ Thể'), findsOneWidget);
      expect(find.text('ĐĂNG NHẬP'), findsOneWidget);
      expect(find.text('ĐĂNG KÝ'), findsOneWidget);

      // Mở Đăng nhập ở chế độ ngang
      await tester.tap(find.text('ĐĂNG NHẬP'));
      await pumpFrames(tester);
      expect(find.byType(AdaptiveTwoPane), findsOneWidget);
      expect(find.text('Điền sẵn tài khoản này'), findsOneWidget);

      // Mở Quên mật khẩu ở chế độ ngang: không có nút phụ dưới đáy, bấm Xác minh tài khoản không nhảy thẳng sang đổi MK
      await tester.ensureVisible(find.text('Quên mật khẩu?'));
      await pumpFrames(tester, count: 4);
      await tester.tap(find.text('Quên mật khẩu?'));
      await pumpFrames(tester);
      expect(find.text('Khôi phục mật khẩu'), findsOneWidget);
      expect(find.byType(AdaptiveTwoPane), findsOneWidget);
      expect(
        find.text('Hoặc gửi liên kết đặt lại qua hộp thư Gmail'),
        findsNothing,
      );
      expect(
        find.widgetWithText(PrimaryButton, 'Xác minh tài khoản'),
        findsOneWidget,
      );

      await tester.enterText(find.byType(TextFormField).first, 'minhanh@gmail.com');
      await pumpFrames(tester, count: 2);
      await tester.tap(find.widgetWithText(PrimaryButton, 'Xác minh tài khoản'));
      await pumpFrames(tester);
      expect(find.text('Xác nhận liên kết trong Gmail'), findsOneWidget);
      expect(find.text('Mật khẩu mới'), findsNothing);

      await tester.tap(find.byTooltip('Quay lại'));
      await pumpFrames(tester);

      // Chuyển sang Đăng ký ở chế độ ngang -> nhập tài khoản mới -> vào Onboarding ngang
      await tester.ensureVisible(find.text('Đăng ký ngay'));
      await pumpFrames(tester, count: 4);
      await tester.tap(find.text('Đăng ký ngay'));
      await pumpFrames(tester);
      expect(find.text('Tạo tài khoản'), findsOneWidget);
      expect(find.byType(AdaptiveTwoPane), findsOneWidget);

      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), 'Lê Minh Khôi');
      await tester.enterText(fields.at(1), 'Minh Khôi');
      await tester.enterText(fields.at(2), 'leminhkhoi2026@gmail.com');
      await tester.enterText(fields.at(3), 'matkhau123');
      await tester.enterText(fields.at(4), 'matkhau123');
      await pumpFrames(tester, count: 3);

      await tester.ensureVisible(find.byType(Checkbox));
      await pumpFrames(tester, count: 3);
      await tester.tap(find.byType(Checkbox));
      await pumpFrames(tester, count: 3);

      await tester.ensureVisible(find.widgetWithText(PrimaryButton, 'Đăng ký'));
      await pumpFrames(tester, count: 3);
      await tester.tap(find.widgetWithText(PrimaryButton, 'Đăng ký'));
      await pumpFrames(tester);

      // Đăng nhập để vào Onboarding nằm ngang
      await tester.enterText(find.byType(TextFormField).last, 'matkhau123');
      await pumpFrames(tester, count: 3);
      await tester.ensureVisible(
        find.widgetWithText(PrimaryButton, 'Đăng nhập'),
      );
      await pumpFrames(tester, count: 3);
      await tester.tap(find.widgetWithText(PrimaryButton, 'Đăng nhập'));
      await pumpFrames(tester);

      expect(find.text('Bước 1 / 4'), findsOneWidget);
      expect(find.text('Thiết lập hồ sơ cá nhân'), findsOneWidget);
    },
  );

  testWidgets(
    'MainScreen xoay ngang: ẩn thanh đáy, dùng thanh bên (đổi trái/phải, thu nhỏ nút nổi) & mở các màn con Cài đặt',
    (tester) async {
      await pumpLandscapeApp(tester);

      await tester.tap(find.text('ĐĂNG NHẬP'));
      await pumpFrames(tester);
      await tester.tap(find.text('Điền sẵn tài khoản này'));
      await pumpFrames(tester, count: 4);
      await tester.ensureVisible(
        find.widgetWithText(PrimaryButton, 'Đăng nhập'),
      );
      await pumpFrames(tester, count: 4);
      await tester.tap(find.widgetWithText(PrimaryButton, 'Đăng nhập'));
      await pumpFrames(tester);

      // Đang ở chế độ ngang: không có AppBottomNav, có AdaptiveSideNav bên trái
      expect(find.byType(AppBottomNav), findsNothing);
      expect(find.byType(AdaptiveSideNav), findsOneWidget);
      expect(find.byType(AdaptiveTwoPane), findsOneWidget);

      // Đổi thanh điều hướng sang bên phải màn hình
      expect(
        tester.widget<AdaptiveSideNav>(find.byType(AdaptiveSideNav)).isRightSide,
        isFalse,
      );
      await tester.tap(find.byTooltip('Đổi bên thanh điều hướng'));
      await pumpFrames(tester, count: 4);
      expect(
        tester.widget<AdaptiveSideNav>(find.byType(AdaptiveSideNav)).isRightSide,
        isTrue,
      );

      // Thu gọn thanh điều hướng thành nút thu nhỏ nổi
      await tester.tap(find.byTooltip('Thu gọn thành nút nổi'));
      await pumpFrames(tester, count: 4);
      expect(find.byType(AdaptiveSideNav), findsNothing);
      expect(find.byKey(const ValueKey('compact_nav_button')), findsOneWidget);

      // Bấm nút nổi -> bung menu điều hướng nhanh -> sang Cài đặt
      await tester.tap(find.byKey(const ValueKey('compact_nav_button')));
      await pumpFrames(tester, count: 6);
      expect(find.text('Điều hướng nhanh'), findsOneWidget);
      await tester.tap(find.text('Cài đặt').last);
      await pumpFrames(tester);

      expect(find.text('minhanh@gmail.com'), findsOneWidget);

      // Mở các màn con trong module nhóm trưởng ở chế độ ngang
      await tester.tap(find.text('Thông tin cá nhân'));
      await pumpFrames(tester);
      expect(find.byType(AdaptiveTwoPane), findsWidgets);
      await tester.tap(find.byIcon(Icons.arrow_back_ios_new_rounded).last);
      await pumpFrames(tester);

      await tester.ensureVisible(find.text('Mục tiêu sức khỏe'));
      await pumpFrames(tester, count: 4);
      await tester.tap(find.text('Mục tiêu sức khỏe'));
      await pumpFrames(tester);
      expect(find.byType(AdaptiveTwoPane), findsWidgets);
      await tester.tap(find.byIcon(Icons.arrow_back_ios_new_rounded).last);
      await pumpFrames(tester);

      Uri? dialedUri;
      HelpSupportScreen.debugUrlLauncher = (uri) async {
        dialedUri = uri;
        return true;
      };
      addTearDown(() => HelpSupportScreen.debugUrlLauncher = null);

      await tester.ensureVisible(find.text('Trợ giúp & hỗ trợ'));
      await pumpFrames(tester, count: 4);
      await tester.tap(find.text('Trợ giúp & hỗ trợ'));
      await pumpFrames(tester);
      expect(find.text('Gửi góp ý ngay'), findsOneWidget);

      final phoneRow = find.byKey(const ValueKey('support_phone_row'));
      await tester.ensureVisible(phoneRow);
      await pumpFrames(tester, count: 4);
      await tester.tap(phoneRow);
      await pumpFrames(tester, count: 4);
      expect(dialedUri?.scheme, 'tel');
      expect(dialedUri?.path, '+84357534303');

      await tester.ensureVisible(find.byTooltip('Quay lại'));
      await pumpFrames(tester, count: 4);
      await tester.tap(find.byTooltip('Quay lại'));
      await pumpFrames(tester);

      // Mở lại nút nổi -> Ghim thanh bên trở lại
      await tester.tap(find.byKey(const ValueKey('compact_nav_button')));
      await pumpFrames(tester, count: 6);
      await tester.tap(find.text('Ghim thanh bên'));
      await pumpFrames(tester, count: 4);
      expect(find.byType(AdaptiveSideNav), findsOneWidget);
    },
  );

  testWidgets(
    '3 khung giao diện ngang cho 3 thành viên (Sức khỏe, Tập luyện, Dinh dưỡng) được kết nối vào MainScreen',
    (tester) async {
      await pumpLandscapeApp(tester);

      await tester.tap(find.text('ĐĂNG NHẬP'));
      await pumpFrames(tester);
      await tester.tap(find.text('Điền sẵn tài khoản này'));
      await pumpFrames(tester, count: 4);
      await tester.ensureVisible(
        find.widgetWithText(PrimaryButton, 'Đăng nhập'),
      );
      await pumpFrames(tester, count: 4);
      await tester.tap(find.widgetWithText(PrimaryButton, 'Đăng nhập'));
      await pumpFrames(tester);

      await tester.tap(
        find.descendant(
          of: find.byType(AdaptiveSideNav),
          matching: find.text('Dinh dưỡng'),
        ),
      );
      await pumpFrames(tester);
      expect(find.byType(NutritionLandscapeView), findsOneWidget);
      expect(find.byType(NutritionColumns), findsOneWidget);
      expect(find.byKey(const PageStorageKey('nutrition-overview')), findsOneWidget);
      expect(find.byKey(const PageStorageKey('nutrition-diary')), findsOneWidget);

      PaintingBinding.instance.imageCache.clear();
      await tester.tap(
        find.descendant(
          of: find.byType(AdaptiveSideNav),
          matching: find.text('Tập luyện'),
        ),
      );
      await pumpFrames(tester);
      expect(find.byType(WorkoutLandscapeView), findsOneWidget);

      PaintingBinding.instance.imageCache.clear();
      await tester.tap(
        find.descendant(
          of: find.byType(AdaptiveSideNav),
          matching: find.text('Sức khỏe'),
        ),
      );
      await pumpFrames(tester);
      expect(find.byType(HealthLandscapeView), findsOneWidget);
    },
  );

  testWidgets(
    'Thanh điều hướng bên trái không tràn khi có tai thỏ/camera đục lỗ (44px) & tương tác Trang chủ mới hoạt động mượt',
    (tester) async {
      tester.view.physicalSize = const Size(844, 390);
      tester.view.devicePixelRatio = 1;
      // Mô phỏng vùng an toàn tai thỏ / đục lỗ 44px bên trái như trên điện thoại thật.
      tester.view.padding = const FakeViewPadding(
        left: 44,
        right: 16,
        top: 24,
        bottom: 16,
      );
      tester.view.viewPadding = const FakeViewPadding(
        left: 44,
        right: 16,
        top: 24,
        bottom: 16,
      );
      addTearDown(tester.view.reset);

      await tester.pumpWidget(const HealthFlowApp());
      await pumpFrames(tester);

      await tester.tap(find.text('ĐĂNG NHẬP'));
      await pumpFrames(tester);
      await tester.tap(find.text('Điền sẵn tài khoản này'));
      await pumpFrames(tester, count: 4);
      await tester.ensureVisible(
        find.widgetWithText(PrimaryButton, 'Đăng nhập'),
      );
      await pumpFrames(tester, count: 4);
      await tester.tap(find.widgetWithText(PrimaryButton, 'Đăng nhập'));
      await pumpFrames(tester);

      // AdaptiveSideNav hiển thị đầy đủ nhãn không bị cắt dù có padding 44px bên trái
      expect(find.byType(AdaptiveSideNav), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(AdaptiveSideNav),
          matching: find.text('Trang chủ'),
        ),
        findsOneWidget,
      );

      // Hero Header mới có Điểm sinh lực
      expect(find.text('Điểm sinh lực'), findsOneWidget);

      // Tương tác 1: Chạm mầm cây đồng hành Flowy
      final plantFinder = find.byKey(const ValueKey('vitality_plant_avatar'));
      await tester.ensureVisible(plantFinder);
      await pumpFrames(tester, count: 4);
      await tester.tap(plantFinder);
      await pumpFrames(tester, count: 6);
      expect(
        find.textContaining('Uống thêm một ngụm nước mát'),
        findsOneWidget,
      );

      // Tương tác 1b: Bể sóng sinh khí & chạm nổ bong bóng xả stress
      final tankFinder = find.byKey(const ValueKey('energy_bubble_tank_canvas'));
      await tester.ensureVisible(tankFinder);
      await pumpFrames(tester, count: 4);
      await tester.tap(tankFinder);
      await pumpFrames(tester, count: 4);
      expect(find.text('Combo x1'), findsOneWidget);
      expect(find.text('Đã nổ: 1 bong bóng'), findsOneWidget);

      await tester.ensureVisible(find.text('Cơn lốc bong bóng'));
      await pumpFrames(tester, count: 4);
      await tester.tap(find.text('Cơn lốc bong bóng'));
      await pumpFrames(tester, count: 4);
      expect(find.text('Combo x3'), findsOneWidget);

      // Tương tác 2: Chọn cảm xúc trong ngày -> mở gợi ý cá nhân hóa
      await tester.ensureVisible(find.text('Hứng khởi'));
      await pumpFrames(tester, count: 4);
      await tester.tap(find.text('Hứng khởi'));
      await pumpFrames(tester, count: 4);
      expect(find.text('Mở Tập luyện'), findsOneWidget);

      // Tương tác 3: Đổi thử thách mini & hoàn thành nhận XP ngay
      await tester.ensureVisible(find.byTooltip('Đổi thử thách khác'));
      await pumpFrames(tester, count: 4);
      await tester.tap(find.byTooltip('Đổi thử thách khác'));
      await pumpFrames(tester, count: 4);
      expect(find.text('Quy tắc mắt 20-20-20'), findsOneWidget);

      await tester.ensureVisible(find.text('Xong ngay'));
      await pumpFrames(tester, count: 4);
      await tester.tap(find.text('Xong ngay'));
      await pumpFrames(tester, count: 4);
      expect(find.text('Thử thách · 10 XP'), findsOneWidget);

      // Tương tác 4: Mở Thở 4-7-8 từ dải Bento ở chế độ ngang (không tràn màn thấp)
      await tester.ensureVisible(find.text('Thở 4-7-8'));
      await pumpFrames(tester, count: 4);
      await tester.tap(find.text('Thở 4-7-8'));
      await pumpFrames(tester);
      expect(find.text('Thở thư giãn'), findsOneWidget);
      await tester.tap(find.byTooltip('Quay lại'));
      await pumpFrames(tester);
    },
  );

  testWidgets(
    'Xoay màn hình dọc <-> ngang khi đang ở Cài đặt hoặc Dinh dưỡng giữ nguyên đúng trang đang mở (không nhảy về Trang chủ)',
    (tester) async {
      // Khởi đầu ở màn dọc (390 x 844)
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(const HealthFlowApp());
      await pumpFrames(tester);

      await tester.tap(find.text('ĐĂNG NHẬP'));
      await pumpFrames(tester);
      await tester.tap(find.text('Điền sẵn tài khoản này'));
      await pumpFrames(tester, count: 4);
      await tester.ensureVisible(
        find.widgetWithText(PrimaryButton, 'Đăng nhập'),
      );
      await pumpFrames(tester, count: 4);
      await tester.tap(find.widgetWithText(PrimaryButton, 'Đăng nhập'));
      await pumpFrames(tester);

      // Chuyển sang tab Cài đặt (index = 4) khi đang cầm dọc
      await tester.tap(
        find.descendant(
          of: find.byType(AppBottomNav),
          matching: find.text('Cài đặt'),
        ),
      );
      await pumpFrames(tester);
      expect(find.text('minhanh@gmail.com'), findsOneWidget);
      expect(find.text('Điểm sinh lực'), findsNothing);

      // Xoay ngang điện thoại (844 x 390): phải giữ nguyên màn Cài đặt, KHÔNG bị nhảy về Trang chủ!
      tester.view.physicalSize = const Size(844, 390);
      await pumpFrames(tester);

      expect(
        tester.widget<AdaptiveSideNav>(find.byType(AdaptiveSideNav)).selectedIndex,
        4,
      );
      expect(find.text('minhanh@gmail.com'), findsOneWidget);
      expect(find.text('Điểm sinh lực'), findsNothing);

      // Đang ở ngang chuyển sang Dinh dưỡng (index = 3), rồi xoay dọc lại -> vẫn giữ đúng Dinh dưỡng!
      await tester.tap(
        find.descendant(
          of: find.byType(AdaptiveSideNav),
          matching: find.text('Dinh dưỡng'),
        ),
      );
      await pumpFrames(tester);
      expect(find.byType(NutritionLandscapeView), findsOneWidget);
      expect(find.byType(NutritionColumns), findsOneWidget);
      expect(find.byKey(const PageStorageKey('nutrition-overview')), findsOneWidget);
      expect(find.byKey(const PageStorageKey('nutrition-diary')), findsOneWidget);

      tester.view.physicalSize = const Size(390, 844);
      await pumpFrames(tester);
      expect(
        tester.widget<AppBottomNav>(find.byType(AppBottomNav)).selectedIndex,
        3,
      );
      expect(find.text('Điểm sinh lực'), findsNothing);
    },
  );
}
