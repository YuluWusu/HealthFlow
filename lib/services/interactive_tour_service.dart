import 'package:flutter/foundation.dart';

import '../data/app_settings_store.dart';

/// Một bước trong chuỗi hướng dẫn tương tác trực tiếp trên giao diện.
class InteractiveTourStep {
  const InteractiveTourStep({
    required this.id,
    required this.tabIndex,
    required this.title,
    required this.description,
    required this.actionHint,
    this.targetTabToTap,
  });

  final String id;

  /// Tab hiện tại đang mở khi hiển thị bước này (`0..4`).
  final int tabIndex;

  /// Tab đích người dùng cần chạm vào vùng khoét sáng để sang bước kế tiếp.
  /// `null` ở bước cuối (hoàn tất).
  final int? targetTabToTap;

  final String title;
  final String description;
  final String actionHint;
}

/// Quản lý trạng thái, lưu trữ SQLite và điều phối luồng hướng dẫn tương tác
/// bắt buộc cho tài khoản mới (và cho phép phát lại từ Cài đặt bất kỳ lúc nào).
class InteractiveTourService extends ChangeNotifier {
  InteractiveTourService._();

  static final InteractiveTourService instance = InteractiveTourService._();

  factory InteractiveTourService() => instance;

  static const String settingKey = 'interactive_tour_status_v1';
  static const String statusPending = 'pending';
  static const String statusDone = 'done';

  static const List<InteractiveTourStep> steps = [
    InteractiveTourStep(
      id: 'tour_home_to_health',
      tabIndex: 0,
      targetTabToTap: 1,
      title: 'Chào mừng đến với HealthFlow!',
      description:
          'Đây là Trang chủ — nơi tổng hợp Điểm Sinh Lực (0–100), tiến độ calo nạp/đốt, lượng nước uống và các thao tác nhanh mỗi ngày.',
      actionHint: 'Hãy chạm vào mục "Sức khỏe" đang phát sáng bên dưới để tiếp tục.',
    ),
    InteractiveTourStep(
      id: 'tour_health_to_workout',
      tabIndex: 1,
      targetTabToTap: 2,
      title: 'Theo dõi Sức khỏe & Nhịp tim PPG',
      description:
          'Ghi nhận cân nặng, BMI, huyết áp, giấc ngủ, đếm bước chân thời gian thực, đo nhịp tim qua camera sau và xuất báo cáo PDF/CSV.',
      actionHint: 'Chạm vào mục "Tập luyện" đang phát sáng để khám phá lộ trình Calisthenics.',
    ),
    InteractiveTourStep(
      id: 'tour_workout_to_nutrition',
      tabIndex: 2,
      targetTabToTap: 3,
      title: 'Tập luyện Calisthenics & Street-Lifting',
      description:
          'Tách rõ Nhóm cơ (Basic & Tạ +kg) và Kỹ năng (Skill Tĩnh, Skill Động lộ trình 14 ngày/bậc & Bổ trợ), kèm 5 chế độ Bấm giờ và Tự tạo bài tập.',
      actionHint: 'Chạm vào mục "Dinh dưỡng" đang phát sáng để xem quản lý bữa ăn.',
    ),
    InteractiveTourStep(
      id: 'tour_nutrition_to_settings',
      tabIndex: 3,
      targetTabToTap: 4,
      title: 'Quản lý Dinh dưỡng & Nước uống',
      description:
          'Ghi bữa ăn bằng kho món Việt hoặc quét mã vạch sản phẩm, theo dõi chi tiết Calo/Macro và đặt lịch nhắc uống nước mỗi ngày.',
      actionHint: 'Chạm vào mục "Cài đặt" đang phát sáng để xem quản lý tài khoản.',
    ),
    InteractiveTourStep(
      id: 'tour_settings_to_home',
      tabIndex: 4,
      targetTabToTap: 0,
      title: 'Cài đặt, Sao lưu & Hướng dẫn',
      description:
          'Tùy chỉnh hồ sơ, mục tiêu sức khỏe, sao lưu/khôi phục dữ liệu và mở lại phần Hướng dẫn tương tác này bất cứ lúc nào khi bạn quên.',
      actionHint: 'Chạm vào mục "Trang chủ" đang phát sáng để hoàn tất hướng dẫn.',
    ),
    InteractiveTourStep(
      id: 'tour_complete',
      tabIndex: 0,
      targetTabToTap: null,
      title: 'Tuyệt vời! Bạn đã sẵn sàng',
      description:
          'Bạn đã nắm toàn bộ 5 khu vực chính của HealthFlow. Chúc bạn duy trì chuỗi tập luyện và sức khỏe thật tốt cùng CLB HUIT Calisthenics!',
      actionHint: 'Bấm "Bắt đầu sử dụng" để đóng hướng dẫn.',
    ),
  ];

  bool _isActive = false;
  int _stepIndex = 0;
  String? _activeUserId;

  bool get isActive => _isActive;
  int get stepIndex => _stepIndex;
  int get totalSteps => steps.length;
  String? get activeUserId => _activeUserId;
  InteractiveTourStep get currentStep => steps[_stepIndex];
  bool get isLastStep => _stepIndex >= steps.length - 1;

  /// Đánh dấu tài khoản mới tạo cần chạy hướng dẫn tương tác bắt buộc.
  Future<void> markPending(String userId) async {
    await AppSettingsStore.instance.setString(
      settingKey,
      statusPending,
      userId: userId,
    );
  }

  /// Kiểm tra trạng thái hướng dẫn của [userId] trong SQLite / SharedPreferences.
  Future<String?> getStatus(String userId) {
    return AppSettingsStore.instance.getString(settingKey, userId: userId);
  }

  /// Tự động bật hướng dẫn bắt buộc cho tài khoản mới (không áp dụng cho tài
  /// khoản dùng thử demo có sẵn để giữ trải nghiệm demo mượt mà).
  Future<bool> checkAndStartIfMandatory({
    required String userId,
    required bool isDemoAccount,
  }) async {
    if (isDemoAccount) return false;
    final status = await getStatus(userId);
    if (status == statusDone) return false;
    // Với tài khoản mới chưa từng hoàn thành (status == null hoặc 'pending'),
    // lưu 'pending' để nếu người dùng tắt app giữa chừng thì mở lại vẫn tiếp tục.
    if (status != statusPending) {
      await markPending(userId);
    }
    _activeUserId = userId;
    _stepIndex = 0;
    _isActive = true;
    notifyListeners();
    return true;
  }

  /// Phát lại toàn bộ hướng dẫn từ đầu (được gọi từ màn hình Cài đặt).
  void replayTour({required String userId}) {
    _activeUserId = userId;
    _stepIndex = 0;
    _isActive = true;
    notifyListeners();
  }

  /// Khi người dùng chạm đúng vào tab đang được khoét sáng trên thanh điều hướng.
  bool handleTargetTabTapped(int tappedTabIndex) {
    if (!_isActive) return false;
    final expected = currentStep.targetTabToTap;
    if (expected == null || expected != tappedTabIndex) return false;
    if (_stepIndex < steps.length - 1) {
      _stepIndex++;
      notifyListeners();
      return true;
    }
    return false;
  }

  /// Người dùng bấm "Bỏ qua bước" -> chuyển sang bước kế tiếp (hoặc kết thúc nếu là bước cuối).
  Future<int?> skipCurrentStep() async {
    if (!_isActive) return null;
    if (_stepIndex < steps.length - 1) {
      _stepIndex++;
      final targetTab = currentStep.tabIndex;
      notifyListeners();
      return targetTab;
    }
    await completeTour();
    return 0;
  }

  /// Hoàn thành tất cả các bước hoặc bấm "Tôi đã biết rồi" -> lưu `done` bền vững.
  Future<void> completeTour() async {
    final uid = _activeUserId;
    _isActive = false;
    _stepIndex = 0;
    if (uid != null && uid.isNotEmpty) {
      await AppSettingsStore.instance.setString(
        settingKey,
        statusDone,
        userId: uid,
      );
    }
    notifyListeners();
  }

  /// Đóng lớp phủ tạm thời khi đăng xuất (không đánh dấu `done` để tài khoản mới
  /// nếu chưa xong vẫn được hướng dẫn lại khi đăng nhập).
  void stopForLogout() {
    if (!_isActive && _activeUserId == null) return;
    _isActive = false;
    _stepIndex = 0;
    _activeUserId = null;
    notifyListeners();
  }
}
