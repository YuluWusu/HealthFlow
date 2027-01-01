# 06 — Kiểm thử, Thực nghiệm và Giới hạn

Chương này tổng hợp trung thực các bằng chứng định lượng truy vết được tại **`ssiic-2026` (`153b23f`)**, phân biệt rõ giữa **kiểm chứng tĩnh / đặc tả cấu hình**, **kết quả eval có ghi nhận chưa tái lập**, và **dữ liệu chưa có**. Chi tiết từng bản ghi nằm trong [docs/experiments/00-README.md](../experiments/00-README.md) và [experiment-inventory.csv](../experiments/experiment-inventory.csv).

## 1. Hai mô hình AI trên thiết bị (TFLite)

| Thuộc tính | `vn_food_lite0_v1.tflite` (Nhận diện món Việt) | `front_lever_form.tflite` (Form Front Lever) |
|---|---|---|
| Kích thước & header | **`13.601.901` B** (~12,97 MiB) · `TFL3` | **`14.424` B** · `TFL3` |
| SHA-256 | `491aaa6e0b280ba348571d3071b848e40c34aa733a928d5323a55a5f0cb83b9a` | `d280fe64f7da677f65fdbc9d81ef0bdd5a4f386db45a7c7c19296c093f3c75b0` |
| Đầu vào / đầu ra | RGB `224×224` → `[1, 30]` lớp (`vn_dishes.txt`) | `[1, 12]` đặc trưng → `[1, 5]` Softmax (5 nhãn) |
| Kết quả / trạng thái | Top-1 **`73,64%`** / Top-3 **`89,65%`** ghi nhận trong `tools/food_model/README.md` trên `3.699` ảnh test (`30vn-food-clean`) | **`not_available`** — chưa có script train, dataset split hay log eval trên `ssiic-2026` |
| Phân loại bằng chứng | `model_evaluation_documented_not_reproduced` (L-BFGS dừng ở `350` vòng; chưa commit `metrics.json`/confusion matrix) | Artifact hợp lệ `TFL3`, chưa có chỉ số accuracy/F1/FPS |

> Ngưỡng client `hasClearLead` (`top1 >= 0.55`, `top1 - top2 >= 0.15`) và `minGoodConfidence = 0.55` là **tham số cấu hình hiển thị**, không phải độ chính xác đo được.

## 2. Thuật toán PPG và PoseAnalyzer

- **`PpgAnalyzer` (`lib/utils/ppg_analyzer.dart`):** nội suy `30 Hz` → lọc thông dải → tự tương quan → dò đỉnh parabol → lọc ngoại lai → BPM & RMSSD. Hiện có **`12` kịch bản kiểm thử hồi quy giả lập** (`synthetic_test` trong `test/ppg_analyzer_test.dart`, xem [ppg_metrics.csv](../experiments/data/ppg_metrics.csv)). Chưa có đối chiếu camera thật với máy đo SpO2/ECG.
- **`PoseAnalyzer` (`lib/features/pose_vision/services/pose_analyzer.dart`):** hỗ trợ 5 bài tập (`Push-up`, `Squat`, `Pull-up`, `Plank`, `Front Lever`) kèm `PoseVoiceCoach` (`emaAlpha = 0.4`, `minLikelihood = 0.5`, hysteresis theo ngưỡng góc). Toàn bộ là **`configuration`**, chưa có log đo FPS/latency hay tỷ lệ đếm sai rep trên video người thật.

## 3. Kiểm toán toàn vẹn dữ liệu

Kết quả chạy [dataset_integrity_audit.py](../../tools/experiments/dataset_integrity_audit.py) tại `153b23f`:

| Tập dữ liệu | Bản ghi | Trùng lặp | Null cốt lõi | Ngoại lệ / Ghi chú |
|---|---:|---:|---:|---|
| `assets/data/vn_foods.json` | `1.000` | `0` | `0` | `1` ngoại lệ Atwater: `vn-0896` (*Cacao Nóng Sữa Đặc*, `163 kcal` so với `204,2 kcal`, lệch `-41,2 kcal`) |
| `assets/data/smart_recipes.json` | `63` | `0` | `0` | `0` ngoại lệ Atwater |
| `assets/data/ingredients.json` | `57` | `0` | `0` | `0` ngoại lệ Atwater |
| `assets/models/vn_dishes.txt` | `30` | `0` | `0` | Không có dòng trống |
| `assets/health/health_knowledge.json` | `46` | `0` | `page=null` (`46`), `pub_date=null` (`10`) | `2.0-draft`, chưa thẩm định lâm sàng |
| `assets/health/health_rules.json` / `health_sources.json` | `32` / `20` | `0` lệch URL | `7` nguồn thiếu ngày | `first_match`, `1.1-draft` |
| `web/portal/public/data/calisthenics_catalog.json` | `178` | `0` lỗi `exerciseId` | `86/178` có ảnh riêng | `16` cây kỹ năng, `95` bậc, `17` giáo án |

## 4. Độ phủ kiểm thử tự động (kiểm đếm tĩnh tại `153b23f`)

| Bộ kiểm thử | Vị trí | Số tệp | Số test tĩnh | Ghi chú chạy runtime |
|---|---|---:|---:|---|
| Flutter / Dart unit & widget | `test/*.dart` | `62` | **`580`** | Bao gồm `auth_security_test.dart`, `batch3_data_integrity_test.dart`, `health_coach_engine_test.dart`, `leverage_calisthenics_upgrade_test.dart`, `pose_exercise_catalog_test.dart` |
| Cloudflare Worker Proxy | `workers/healthflow-api/test/worker.test.ts` | `1` | **`11`** | Gồm RS256 JWKS, `email_not_verified` `403`, prompt isolation, USDA telemetry |
| Firestore Security Rules | `tests/firestore-rules/firestore.rules.test.mjs` | `1` | **`7`** | Emulator owner-only, cấm field auth/secret, default-deny |
| Local USDA/Proxy Node | `backend/usda.test.mjs` | `1` | **`2`** | Kiểm tra chuyển tiếp & validation |
| Web Portal Dinh dưỡng | `web/portal/tests/nutrition.test.mjs` | `1` | **`7`** | Planner, exclusions, shopping savings, Vietnamese search, CSV, OCR parser |
| **Tổng cộng** | — | **`66`** | **`607`** | **Chưa chạy runtime toàn bộ trên host Windows này** (đã chạy targeted `flutter test` cho cụm Tập luyện & Pose Vision) |

## 5. Giới hạn còn tồn tại và hướng phát triển

| Hạn chế | Mức độ | Hướng khắc phục đề xuất |
|---|---|---|
| Chưa commit `metrics.json`, confusion matrix, per-class F1 của `vn_food_lite0_v1.tflite`; L-BFGS dừng ở `350` vòng | Cao | Tăng `max_iter`/tinh chỉnh solver khi train lại và lưu JSON metrics gọn vào repo |
| Thiếu dữ liệu huấn luyện và log eval cho `front_lever_form.tflite` | Cao | Thu thập bộ video chuẩn có đồng thuận, ghi split theo người tập và xuất F1/confusion matrix |
| Kho tri thức `2.0-draft` chưa thẩm định lâm sàng; 4 nguồn Bộ Y tế cần đối chiếu PDF gốc/hiệu lực | Cao | Đối chiếu `moh.gov.vn`/`kcb.vn` và phối hợp bác sĩ duyệt nội dung |
| Chưa có đo PPG camera thật và benchmark FPS/RAM/latency trên thiết bị Android/iOS đích | Trung bình | Thực hiện đo kiểm đối chiếu SpO2 và profiling thực tế |
| R8 đang tạm tắt ở bản Android pilot; `IsolateRateLimiter` chỉ cục bộ từng isolate | Trung bình | Rà proguard rules để bật lại R8; cấu hình Cloudflare WAF Rate Limiting nếu mở rộng tải |
| Ngoại lệ Atwater `vn-0896` (`-41,2 kcal`) | Thấp | Xác minh lại nguồn dinh dưỡng gốc và cập nhật nếu nhập sai |
| **Khảo sát người dùng SUS** | Ngoài phạm vi | Không nằm trong phạm vi hồ sơ này (không ghi nhận số liệu giả) |
