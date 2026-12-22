import 'package:flutter/material.dart';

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
    this.highlights = const [],
    this.icon = Icons.explore_rounded,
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

  /// Các gạch đầu dòng thao tác cụ thể tại khu vực hiện tại.
  final List<String> highlights;
  final IconData icon;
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
      icon: Icons.home_rounded,
      title: 'Trang chủ — Trung tâm sức khỏe hằng ngày',
      description:
          'Nơi gom toàn bộ bức tranh cơ thể của bạn trên một màn hình: mô hình cơ thể, calo nạp vào, macro, vận động và lượng nước trong ngày.',
      highlights: [
        'Xem nhanh cân nặng, mỡ cơ thể, cơ bắp và BMI quanh mô hình',
        'Dùng cụm nút tròn thao tác nhanh để ghi bữa ăn, tập hoặc uống nước',
      ],
      actionHint: 'Chạm vào mục "Sức khỏe" đang phát sáng bên dưới để tiếp tục.',
    ),
    InteractiveTourStep(
      id: 'tour_health_to_workout',
      tabIndex: 1,
      targetTabToTap: 2,
      icon: Icons.favorite_rounded,
      title: 'Sức khỏe — Vòng tròn chỉ số tùy chỉnh',
      description:
          'Theo dõi tiến độ nhập và trạng thái ổn định của từng chỉ số bạn quan tâm, chủ động nhắc lịch đo định kỳ và xem biểu đồ lịch sử.',
      highlights: [
        'Bấm "Tùy chỉnh" trên vòng tròn để chọn các chỉ số muốn theo dõi',
        'Chạm vào chỉ số còn thiếu hoặc cần chú ý để ghi nhận ngay',
      ],
      actionHint: 'Chạm vào mục "Tập luyện" đang phát sáng để xem kế hoạch rèn luyện.',
    ),
    InteractiveTourStep(
      id: 'tour_workout_to_nutrition',
      tabIndex: 2,
      targetTabToTap: 3,
      icon: Icons.fitness_center_rounded,
      title: 'Tập luyện — Lộ trình, Bấm giờ & Camera',
      description:
          'Tách rõ bài tập theo Nhóm cơ và Kỹ năng theo cấp độ, kèm đồng hồ bấm giờ Tabata/EMOM, camera hỗ trợ đếm nhịp và báo cáo tuần.',
      highlights: [
        'Chọn mục tiêu tuần ở ngay đầu trang để giữ nhịp tập đều đặn',
        'Dùng nút tìm kiếm trên header để tra cứu nhanh thư viện động tác',
      ],
      actionHint: 'Chạm vào mục "Dinh dưỡng" đang phát sáng để quản lý bữa ăn.',
    ),
    InteractiveTourStep(
      id: 'tour_nutrition_to_settings',
      tabIndex: 3,
      targetTabToTap: 4,
      icon: Icons.restaurant_menu_rounded,
      title: 'Dinh dưỡng — Nhật ký & Thực đơn cân bằng',
      description:
          'Ghi nhanh 4 bữa ăn bằng tìm kiếm món Việt, thực phẩm quốc tế, mã vạch hoặc chụp ảnh; theo dõi calo, macro và nước uống đồng bộ.',
      highlights: [
        'Dùng tab "Thực đơn" để ghép món tự nấu và gợi ý bữa ăn phù hợp',
        'Bật nhắc giờ ăn & uống nước ở nút chuông góc trên bên phải',
      ],
      actionHint: 'Chạm vào mục "Cài đặt" đang phát sáng để tùy chỉnh cá nhân.',
    ),
    InteractiveTourStep(
      id: 'tour_settings_to_home',
      tabIndex: 4,
      targetTabToTap: 0,
      icon: Icons.settings_rounded,
      title: 'Cài đặt — Mục tiêu, Giao diện & Hỗ trợ',
      description:
          'Khi bạn cập nhật cân nặng, chiều cao hoặc nhu cầu (giảm mỡ, duy trì, tăng cơ), hệ thống tự động điều chỉnh mục tiêu calo và nước.',
      highlights: [
        'Chuyển đổi Giao diện Sáng / Tối đồng bộ toàn ứng dụng',
        'Mở lại "Hướng dẫn tương tác" tại đây bất cứ lúc nào cần xem lại',
      ],
      actionHint: 'Chạm vào mục "Trang chủ" đang phát sáng để hoàn tất hướng dẫn.',
    ),
    InteractiveTourStep(
      id: 'tour_complete',
      tabIndex: 0,
      targetTabToTap: null,
      icon: Icons.check_circle_rounded,
      title: 'Sẵn sàng đồng hành cùng bạn!',
      description:
          'Bạn đã nắm rõ cách 3 khu vực Sức khỏe, Tập luyện và Dinh dưỡng phối hợp nhịp nhàng trong HealthFlow. Hãy bắt đầu ghi nhận chỉ số hoặc bữa ăn đầu tiên nhé.',
      highlights: [
        'Mọi dữ liệu được lưu an toàn ngay trên thiết bị của bạn',
        'Bạn có thể tùy chỉnh lại mục tiêu và nhắc nhở bất kỳ lúc nào',
      ],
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
