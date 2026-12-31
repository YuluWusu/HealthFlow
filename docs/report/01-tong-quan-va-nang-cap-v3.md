# 01 — Tổng quan Đề tài và Nâng cấp v3.0.0+12

## 1. Đặt vấn đề và mục tiêu

Người dùng phổ thông tại Việt Nam thường phải dùng rời rạc nhiều ứng dụng cho theo dõi sức khỏe, tra cứu món ăn Việt và tập luyện bodyweight. **HealthFlow** giải quyết bài toán này trên một ứng dụng **offline-first** duy nhất, bảo đảm:

- Hoạt động không phụ thuộc mạng đối với ghi nhận chỉ số, thực đơn, bài tập và phân tích lõi.
- Bảo vệ khóa API và dữ liệu sức khỏe cá nhân bằng kiến trúc phân tách Client / Worker Proxy / Firestore Rules.
- Cung cấp thông tin sức khỏe có trích dẫn nguồn rõ ràng và luôn giữ vai trò tham khảo giáo dục (không thay thế chẩn đoán bác sĩ).

## 2. Ba trụ cột chức năng

| Trụ cột | Chức năng chính | Công nghệ / Dữ liệu cốt lõi |
|---|---|---|
| **Sức khỏe** | Ghi nhận cân nặng, BMI châu Á, huyết áp, đường huyết, nhịp tim, giấc ngủ, số bước; đo nhịp tim/HRV qua camera PPG; xuất PDF/CSV | SQLite `v5`, `PpgAnalyzer`, `HealthRuleEngine` (`32` rules), `HealthRagService` (`46` chunks) |
| **Calisthenics & AI Camera** | `166` bài tập, `16` cây kỹ năng (`12` tĩnh + `4` động, `95` bậc), `13` giáo án, hệ phân hạng đòn bẩy `A`–`H+` (LDI cá nhân hóa), Level Test 4 trụ cột, bấm giờ Arena, nhận diện tư thế 5 bài và đánh giá form Front Lever | `PoseAnalyzer` (Google ML Kit Pose), `front_lever_form.tflite` (`14.424` B), `PoseVoiceCoach` |
| **Dinh dưỡng Việt** | Thư viện `1.000` món Việt, `63` công thức Smart Meal, `57` nguyên liệu, quét mã vạch Open Food Facts, tra cứu USDA qua proxy, gợi ý tên món từ ảnh | `vn_food_lite0_v1.tflite` (`30` lớp món), ML Kit OCR, `SmartMealPlanner` |

## 3. Lộ trình nâng cấp từ v2.2.0+8 lên v3.0.0+12

| Mốc commit | Phiên bản / Đợt | Nội dung nâng cấp trọng tâm |
|---|---|---|
| `d18f67c` | `v2.2.0+8` (PR #34–#41) | Hoàn thiện Smart Meal Planner, nhận diện món Việt offline, kho tri thức 46 chunks, `firestore.rules`, Web Portal đầu tiên và GitHub Actions Node 24 |
| `a3f521d` | `v2.4.0+10` | Thiết kế lại Trang chủ, khép kín Adaptive Goal & Smart Cadence |
| `5aa1f22` | **`v3.0.0+12`** | Design System Emerald Glassmorphism (`lib/design_system/`, `12` tệp), Dark Mode toàn ứng dụng, Vòng tròn chỉ số tùy chỉnh (`X/Y` đã nhập), nâng cấp `InteractiveTourOverlay` |
| `6b1fde7` | **Batch 1–4** | Sửa UI P0/Mojibake, khóa API key ở bản Release, chặn demo auth bypass, SQLite `v5` đa người dùng, Worker/AI safety (`email_not_verified`, `<user_health_context>`), cấu hình ký Release Android |
| `413d3e7` | PR #49 | Gỡ `.github/workflows/build-mobile.yml` khỏi `ssiic-2026`; chuyển `deploy-web-portal.yml` sang quét lại catalog khi release |
| `254230b` | PR #50 | Nâng cấp `download.html` phòng lỗi `"Định dạng không được hỗ trợ"` khi quét QR trong Zalo và các in-app browser |
| `557bafb` | PR #51 | Bổ sung trang giới thiệu Sức khỏe (`web/portal/public/health/`) và gỡ badge `.hf-pill` trên hero |
| `153b23f` | Nutrition showcase | Chuyển `web/portal/public/nutrition/` thành trang trưng bày sản phẩm duyệt `1.000` món Việt |

## 4. Chi tiết nâng cấp giao diện & độ tin cậy (v3.0.0+12 + Batch 1)

- **Design System dùng chung (`lib/design_system/` — `12` tệp):** chuẩn hóa màu sắc Emerald, nền glassmorphism, thẻ, biểu đồ tương tác (`hf_charts.dart`), và độ tương phản Dark Mode đồng bộ trên các phân hệ Sức khỏe, Dinh dưỡng và Tập luyện.
- **Vòng tròn chỉ số tùy chỉnh:** thay thế hiển thị điểm `/100` trên UI bằng tiến độ `X/Y` chỉ số đã ghi nhận trong ngày, cấu hình lưu cục bộ theo từng người dùng qua `SharedPreferences`.
- **Cải thiện ổn định giao diện (Batch 1):** sửa lỗi mã hóa UTF-8/Mojibake và BOM trong `main_screen.dart`, `help_support_screen.dart`, `pubspec.yaml`; sửa Dark Mode còn sót ở `custom_workout_screens.dart`, `health_report_sheet.dart`, `adaptive_layout.dart`; ẩn nút Apple Sign-In stub trên Android.
- **Kết quả kiểm thử đính kèm commit `5aa1f22`:** theo commit message gốc của nhóm trưởng, bản `5aa1f22` ghi nhận `flutter analyze` `0 issues` và `flutter test` `536/536 passed` (chưa chạy lại trên môi trường Windows kiểm toán hiện tại).

## 5. Tài liệu liên quan

- Kiến trúc dữ liệu và SQLite `v5`: [02-kien-truc-he-thong-va-du-lieu.md](./02-kien-truc-he-thong-va-du-lieu.md)
- Kiến trúc bảo mật và AI safety: [03-kien-truc-bao-mat.md](./03-kien-truc-bao-mat.md)
- Bảng truy vết commit chi tiết: [07-phu-luc-truy-vet.md](./07-phu-luc-truy-vet.md)
