import 'package:flutter/material.dart';

import '../../widgets/adaptive_layout.dart';
import '../workout_screen.dart';

/// ============================================================================
/// GIAO DIỆN NẰM NGANG — MODULE TẬP LUYỆN
/// (Dành riêng cho thành viên phụ trách Module Luyện tập thể chất)
///
/// HƯỚNG DẪN CHO THÀNH VIÊN:
/// 1. CHỈ viết giao diện nằm ngang của module Tập luyện ngay trong file này.
///    TUYỆT ĐỐI KHÔNG tự tạo thêm file rời bên ngoài để tránh rối cấu trúc đồ án
///    và xung đột Git với các thành viên khác.
/// 2. `MainScreen` đã tự động chuyển sang `WorkoutLandscapeView` khi điện thoại
///    xoay ngang (`AdaptiveLayout.isLandscape(context) == true`).
/// 3. Có thể dùng sẵn `AdaptiveTwoPane` trong `lib/widgets/adaptive_layout.dart`
///    để chia cột trái (Tiến độ ngày / Chuỗi Streak / Chương trình tập) và cột phải
///    (Danh sách bài tập / Báo cáo tuần), lấy dữ liệu từ `AppScope.of(context).workout`
///    và `AuthScope.of(context)`.
/// ============================================================================
class WorkoutLandscapeView extends StatelessWidget {
  const WorkoutLandscapeView({super.key});

  @override
  Widget build(BuildContext context) {
    // TODO(workout-member): Thiết kế bố cục 2 cột nằm ngang cho module Tập luyện
    // tại đây (dùng AdaptiveTwoPane) thay cho khung mặc định bên dưới.
    return const TeammateLandscapeSlot(
      moduleName: 'Tập luyện',
      child: WorkoutScreen(),
    );
  }
}
