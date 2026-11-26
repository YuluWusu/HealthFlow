# Quy ước Giao diện Nằm ngang (Landscape) cho các thành viên HealthFlow

Thư mục `lib/screens/landscape/` được tạo sẵn theo đúng cấu trúc phân tách của `lib/data/db/tables/` để mỗi thành viên làm giao diện điện thoại xoay ngang **mà không sinh thêm file rời bên ngoài và không gây xung đột Git**:

| Module | Thành viên làm trực tiếp trong file |
|---|---|
| Tài khoản, Onboarding, Trang chủ, Cài đặt & Thanh điều hướng ngang | Đã hoàn thiện sẵn bởi Nhóm trưởng |
| Module Sức khỏe | `lib/screens/landscape/health_landscape_view.dart` |
| Module Tập luyện | `lib/screens/landscape/workout_landscape_view.dart` |
| Module Dinh dưỡng | `lib/screens/landscape/nutrition_landscape_view.dart` |

## Quy tắc bắt buộc
1. **Không tạo thêm file mới rải rác bên ngoài**: toàn bộ widget giao diện ngang của module nào đặt gọn trong đúng file `*_landscape_view.dart` của module đó.
2. **Không sửa `main_screen.dart`**: `MainScreen` đã tự nhận diện `AdaptiveLayout.isLandscape(context)` (ẩn thanh điều hướng đáy, chuyển sang thanh điều hướng dọc bên trái/phải hoặc nút thu nhỏ nổi) và tự render `HealthLandscapeView`, `WorkoutLandscapeView`, `NutritionLandscapeView`.
3. **Tận dụng bộ khung dùng chung** trong `lib/widgets/adaptive_layout.dart`:
   - `AdaptiveLayout.isLandscape(context)` để kiểm tra chế độ xoay ngang trên các màn hình con (nếu có).
   - `AdaptiveTwoPane(left: ..., right: ...)` để chia 2 cột tự cuộn độc lập, tránh lỗi `RenderFlex overflowed` khi chiều cao màn hình ngang chỉ khoảng `360–412 px`.
