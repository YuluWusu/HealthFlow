# 05 — Phát hiện Mới & Hạn chế

## 1. Phát hiện kỹ thuật & dữ liệu (trên `ssiic-2026`, `153b23f`)

| Mã | Mức độ | Phân hệ | Phát hiện | Trạng thái / Khuyến nghị |
|---|---|---|---|---|
| `F-01` | Cao | AI / Food Model | `vn_food_lite0_v1.tflite` khớp chính xác SHA-256, nhưng bộ tối ưu L-BFGS dừng ở `350` vòng trước khi hội tụ và **chưa commit `build/vntrain/metrics.json` / confusion matrix / per-class F1**. | Lưu artifact eval raw vào repo (dung lượng nhỏ, dạng JSON/CSV) khi huấn luyện lại. |
| `F-02` | Cao | AI / Pose | `front_lever_form.tflite` (`14.424` bytes) **không có** dataset, split, script train hay log eval trong nhánh `ssiic-2026`. | Bổ sung artifact truy vết hoặc ghi rõ chỉ là model thử nghiệm. |
| `F-03` | Cao | Health / Clinical | `BYT-01`, `BYT-02`, `BYT-06` còn trỏ bản đăng lại `thuvienphapluat.vn`; `32` rule chưa có bác sĩ thẩm định lâm sàng (`draft`). | Đối chiếu PDF gốc `moh.gov.vn`/`kcb.vn` và thẩm định chuyên môn trước khi công bố lâm sàng. |
| `F-04` | Trung bình | Nutrition Data | `vn_foods.json` bản ghi `vn-0896` (*Cacao Nóng Sữa Đặc*) ghi `163 kcal` trong khi `4P+4C+9F = 204,2 kcal` (lệch `-41,2 kcal`). | Xác minh lại nguồn dinh dưỡng và hiệu chỉnh nếu là lỗi nhập liệu. |
| `F-05` | Trung bình | PPG | Chưa có dữ liệu camera PPG thực tế đối chiếu máy đo SpO2/ECG; hiện chỉ có test hồi quy giả lập. | Thực hiện đo kiểm thực tế có đồng thuận người tham gia nếu muốn công bố độ chính xác. |
| `F-06` | Trung bình | Performance | Chưa có benchmark latency/FPS/RAM thực tế trên thiết bị Android/iOS đích cho ML Kit Pose, `vn_food_lite0_v1.tflite`, `front_lever_form.tflite`. | Chạy profile trên điện thoại thật và lưu cấu hình thiết bị + số lần đo. |
| `F-07` | Thấp | Security (đã xử lý) | API key hardcode, lỗ hổng `SyncService` dùng `userId` caller, và rủi ro Release/Auth/Prompt Injection đã được gia cố qua PR #34, #36, #39 và Batch 2–4 (`6b1fde7`: `ApiConfig` khóa key thô ở Release, `email_not_verified` `403`, `<user_health_context>`, SQLite `v5` đa người dùng, `allowBackup="false"`, `usesCleartextTraffic="false"`). | Lưu ý key USDA cũ từng tồn tại trong lịch sử Git cần thu hồi/xoay vòng phía nhà cung cấp. |
| `F-08` | Thấp | Rate Limiting | `IsolateRateLimiter` trong Worker chỉ giới hạn trong từng isolate. | Bật Cloudflare WAF Rate Limiting Rules nếu cần giới hạn toàn cục. |

## 2. Hạn chế chưa hoàn thành / ngoài phạm vi

1. **Chưa chạy runtime test suite** (`60` file Dart / `546` static calls, `11` test Worker, `7` test Firestore rules, `2` test proxy Node, `7` test Web Portal nutrition = `573` test tĩnh) trên máy kiểm toán Windows này.
2. **Chưa có kết quả đo lặp lại** cho `73,64%` Top-1 / `89,65%` Top-3 của `vn_food_lite0_v1.tflite` (cần tải ~5 GB `30vn-food-clean` để tái lập `train.py`).
3. **SUS user study** nằm ngoài phạm vi nhiệm vụ của hồ sơ này theo xác nhận của chủ nhiệm task.
