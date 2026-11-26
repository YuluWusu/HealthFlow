import 'package:flutter/material.dart';

import '../../widgets/adaptive_layout.dart';
import '../nutrition_screen.dart';

/// ============================================================================
/// GIAO DIỆN NẰM NGANG — MODULE DINH DƯỠNG
/// (Dành riêng cho thành viên phụ trách Module Quản lý dinh dưỡng & Nước uống)
///
/// HƯỚNG DẪN CHO THÀNH VIÊN:
/// 1. CHỈ viết giao diện nằm ngang của module Dinh dưỡng ngay trong file này.
///    TUYỆT ĐỐI KHÔNG tự tạo thêm file rời bên ngoài để tránh rối cấu trúc đồ án
///    và xung đột Git với các thành viên khác.
/// 2. `MainScreen` đã tự động chuyển sang `NutritionLandscapeView` khi điện thoại
///    xoay ngang (`AdaptiveLayout.isLandscape(context) == true`).
/// 3. Có thể dùng sẵn `AdaptiveTwoPane` trong `lib/widgets/adaptive_layout.dart`
///    để chia cột trái (Tổng quan Calo / Macro / Nước uống) và cột phải
///    (Nhật ký các bữa ăn Sáng - Trưa - Tối - Phụ & Thống kê), lấy dữ liệu từ
///    `AppScope.of(context).nutrition` và `AuthScope.of(context)`.
/// ============================================================================
class NutritionLandscapeView extends StatelessWidget {
  const NutritionLandscapeView({super.key});

  @override
  Widget build(BuildContext context) {
    // TODO(nutrition-member): Thiết kế bố cục 2 cột nằm ngang cho module Dinh dưỡng
    // tại đây (dùng AdaptiveTwoPane) thay cho khung mặc định bên dưới.
    return const TeammateLandscapeSlot(
      moduleName: 'Dinh dưỡng',
      child: NutritionScreen(),
    );
  }
}
