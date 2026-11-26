import 'package:flutter/material.dart';

import '../../widgets/adaptive_layout.dart';
import '../health_screen.dart';

/// ============================================================================
/// GIAO DIỆN NẰM NGANG — MODULE SỨC KHỎE
/// (Dành riêng cho thành viên phụ trách Module Theo dõi chỉ số sức khỏe)
///
/// HƯỚNG DẪN CHO THÀNH VIÊN:
/// 1. CHỈ viết giao diện nằm ngang của module Sức khỏe ngay trong file này.
///    TUYỆT ĐỐI KHÔNG tự tạo thêm file rời bên ngoài để tránh rối cấu trúc đồ án
///    và xung đột Git với các thành viên khác.
/// 2. `MainScreen` đã tự động chuyển sang `HealthLandscapeView` khi điện thoại
///    xoay ngang (`AdaptiveLayout.isLandscape(context) == true`).
/// 3. Có thể dùng sẵn `AdaptiveTwoPane` trong `lib/widgets/adaptive_layout.dart`
///    để chia cột trái (Tổng quan / Bước chân / Công cụ thông minh) và cột phải
///    (Biểu đồ / Lịch / Lịch sử), lấy dữ liệu từ `AppScope.of(context).health`
///    và `AuthScope.of(context)`.
/// ============================================================================
class HealthLandscapeView extends StatelessWidget {
  const HealthLandscapeView({super.key});

  @override
  Widget build(BuildContext context) {
    // TODO(health-member): Thiết kế bố cục 2 cột nằm ngang cho module Sức khỏe
    // tại đây (dùng AdaptiveTwoPane) thay cho khung mặc định bên dưới.
    return const TeammateLandscapeSlot(
      moduleName: 'Sức khỏe',
      child: HealthScreen(),
    );
  }
}
