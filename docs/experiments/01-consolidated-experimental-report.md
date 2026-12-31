# 01 — Báo cáo Thực nghiệm Tổng hợp (`ssiic-2026`)

- **Base commit được kiểm toán:** `153b23f` (`Present nutrition as a browsable product showcase`)
- **Phiên bản ứng dụng:** `3.0.0+12` (`pubspec.yaml`, schema SQLite `v5`)
- **Ngày cập nhật:** `2026-12-31`
- **Phạm vi SUS:** **Ngoài phạm vi** — phần khảo sát người dùng SUS không thuộc nhiệm vụ của hồ sơ này và không có dữ liệu trong báo cáo.

## 1. Tổng quan dự án & phạm vi

HealthFlow là ứng dụng Flutter **offline-first** (SQLite `v5` + tùy chọn đồng bộ Firebase + proxy Cloudflare Worker) gồm 3 phân hệ: **Sức khỏe**, **Calisthenics & AI Camera**, và **Dinh dưỡng Việt**. Báo cáo này tổng hợp toàn bộ bằng chứng định lượng truy vết được trên nhánh `ssiic-2026` (`153b23f`).

## 2. Bằng chứng hiện có trên `ssiic-2026`

Xem chi tiết từng bản ghi tại [experiment-inventory.csv](experiment-inventory.csv):

- **2 mô hình TFLite** đã kiểm tra header `TFL3`, kích thước và SHA-256:
  - `assets/models/vn_food_lite0_v1.tflite` (`13.601.901` bytes, `sha256: 491aaa6e0b280ba348571d3071b848e40c34aa733a928d5323a55a5f0cb83b9a`). Tài liệu `tools/food_model/README.md` ghi nhận trên `3.699` ảnh test của `30vn-food-clean`: **Top-1 `73,64%`**, **Top-3 `89,65%`** (phân loại `model_evaluation_documented_not_reproduced` vì `build/vntrain/metrics.json` không được commit).
  - `assets/models/front_lever_form.tflite` (`14.424` bytes, `sha256: d280fe64f7da677f65fdbc9d81ef0bdd5a4f386db45a7c7c19296c093f3c75b0`). Không có artifact training/evaluation (dataset, split, accuracy, F1, confusion matrix) trên nhánh `ssiic-2026`.
- **PPG (`lib/utils/ppg_analyzer.dart`):** chỉ có **12 kịch bản kiểm thử hồi quy giả lập** (7 mức BPM + 1 mức nhiễu cao + 1 cặp HRV + 3 bài từ chối tín hiệu rác/phẳng/ngắn). Chưa có dữ liệu PPG camera thật đối chiếu máy đo chuẩn.
- **PoseAnalyzer:** đã mở rộng hỗ trợ **Push-up, Squat, Pull-up, Plank, Front Lever** cùng `PoseVoiceCoach` (`2b1ddd6`). Mọi con số góc khớp là ngưỡng cấu hình (`configuration`), không phải độ chính xác đo thực tế.
- **Bộ kiểm thử tự động (kiểm đếm tĩnh):** `60` file Dart (`546` lệnh `test()`/`testWidgets()`), `workers/healthflow-api/test/worker.test.ts` (`11` test), `tests/firestore-rules/firestore.rules.test.mjs` (`7` test), `backend/usda.test.mjs` (`2` test), `web/portal/tests/nutrition.test.mjs` (`7` test) — tổng **`573` test tĩnh**. Chưa chạy runtime trên máy host Windows này.

## 3. Đánh giá kỹ thuật mô hình AI

Xem phân tích đầy đủ tại [02-technical-evaluation.md](02-technical-evaluation.md).

## 4. Toàn vẹn & chất lượng dữ liệu

Xem kết quả chạy `tools/experiments/dataset_integrity_audit.py` tại [03-dataset-integrity-audit.md](03-dataset-integrity-audit.md). Điểm nổi bật:
- `vn_foods.json`: `1.000` món, `0` trùng ID/tên, `0` null ở 8 trường dinh dưỡng chính, phát hiện **1 ngoại lệ năng lượng** (`vn-0896` *Cacao Nóng Sữa Đặc*: `163 kcal` so với ước tính Atwater `204,2 kcal`, lệch `-41,2 kcal`).
- `smart_recipes.json`: `63` công thức, `0` trùng ID/tiêu đề, `0` ngoại lệ Atwater.
- `ingredients.json`: `57` nguyên liệu, `0` trùng ID, `0` ngoại lệ Atwater.
- `health_knowledge.json`: `46` mục (`0` trùng ID/text), khớp `20/20` URL với `health_rules.json` (`32` rule, `first_match`) và `health_sources.json`.

## 5. Hiệu năng ứng dụng & hệ thống

Chưa có phép đo benchmark thực tế (latency ms, FPS trên thiết bị đích, RAM, pin) được commit trong `ssiic-2026`. Các giá trị như `sampleRate = 30 Hz` của PPG hay mục tiêu `30 FPS` ghi trong comment của `form_evaluator.dart` đều được phân loại là **`configuration` / `target`**, không phải kết quả benchmark.

## 6. Thay đổi & cải thiện qua PR #34–#51

- **PR #34 (`15b7183`):** Smart Meal Planner (63 công thức), nhận diện món Việt offline (`vn_food_lite0_v1.tflite`), định tuyến USDA qua proxy, Pose Voice Coach + Squat/Pull-up/Plank.
- **PR #35 (`071679d`) & PR #37 (`6d710ae`):** Mở rộng kho tri thức lên `46` chunk trích dẫn nguồn, loại trùng `sections_used`, bổ sung `BP-04` cho `BP-AHA-DIFF`, siết test validation.
- **PR #36 (`304cd3e`) & PR #39 (`812eb64`):** Bổ sung `firestore.rules` + 7 test emulator, sửa `SyncService` dùng `fbUser.uid`, tài liệu triển khai Cloudflare CLI, và telemetry cho lỗi USDA.
- **PR #38 (`beb4efe`) & PR #41 (`d18f67c`):** Web portal Bootstrap khớp nhận diện app mobile, tự cập nhật APK/QR theo Release, nâng GitHub Actions lên Node.js 24.
- **`5aa1f22` (`v3.0.0+12`):** Design System Emerald Glassmorphism (`lib/design_system/`), Dark Mode toàn app, Vòng tròn chỉ số sức khỏe tùy chỉnh, cải tiến InteractiveTourOverlay.
- **`6b1fde7` (Batch 1–4):** Sửa UI P0/Mojibake, khóa API key thô ở Release (`ApiConfig`), chặn demo auth bypass, SQLite `v5` cô lập đa người dùng (`user_id`), chặn `email_not_verified` `403` + cô lập `<user_health_context>` chống prompt injection, cổng sinh hiệu nguy cấp trước từ khóa, `allowBackup="false"`, `usesCleartextTraffic="false"`.
- **PR #49 (`413d3e7`), PR #50 (`254230b`), PR #51 (`557bafb`) & `153b23f`:** Bỏ `build-mobile.yml` trên `ssiic-2026`, xử lý tải QR trong trình duyệt tích hợp (`download.html`), bổ sung Health showcase (`health/`) và Nutrition showcase (`nutrition/`).

## 7. Phát hiện mới & hạn chế

Xem đầy đủ tại [05-findings-and-limitations.md](05-findings-and-limitations.md).

## 8. Kết luận chất lượng kỹ thuật

- **Điểm mạnh có bằng chứng:** kiến trúc offline-first rõ ràng (SQLite `v5`), 2 file `.tflite` hợp lệ (`TFL3`) và khớp SHA-256, dữ liệu dinh dưỡng/y khoa nhất quán cao (chỉ 1 ngoại lệ Atwater nhỏ `vn-0896`), bảo mật API key, AI safety & Firestore rules được tách lớp bài bản, phạm vi test tĩnh rộng (`60` file Dart / `546` test + `27` test JS/TS = `573` test tĩnh).
- **Khoảng trống chưa thể kết luận:** chưa có artifact raw (`metrics.json`, confusion matrix, per-class F1) của `vn_food_lite0_v1.tflite` và `front_lever_form.tflite`; chưa có phép đo PPG camera thực tế hay benchmark FPS/latency trên điện thoại thật; chưa chạy runtime `flutter test`/`node --test`/`firebase emulators` trên môi trường kiểm toán này; phần `SUS` nằm ngoài phạm vi hồ sơ này.
- **Không khẳng định:** báo cáo **không** khẳng định độ chính xác lâm sàng, mức độ sẵn sàng sản xuất y tế, hay FPS thực tế khi chưa có bằng chứng đo lường tương ứng.
