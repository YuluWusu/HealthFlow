# 02 — Đánh giá Kỹ thuật Mô hình AI & Thuật toán

- **Commit kiểm toán:** `153b23f` (`ssiic-2026`)
- **Công cụ kiểm tra:** `python tools/experiments/dataset_integrity_audit.py`

## 1. Mô hình `vn_food_lite0_v1.tflite` (Nhận diện 30 món Việt)

| Thuộc tính | Giá trị xác minh | Nguồn truy vết |
|---|---|---|
| Đường dẫn & kích thước | `assets/models/vn_food_lite0_v1.tflite` · **`13.601.901` bytes** (~12,97 MiB) | `dataset_integrity_audit.py` |
| Header & SHA-256 | `TFL3` · **`491aaa6e0b280ba348571d3071b848e40c34aa733a928d5323a55a5f0cb83b9a`** (khớp 100% README) | `tools/food_model/README.md:13` |
| Kiến trúc gốc | Google EfficientNet-Lite0 float32 (đóng băng backbone 1.280 chiều, huấn luyện linear head) | `tools/food_model/train.py` |
| Input / Output | RGB `224 × 224`, chuẩn hóa `(x - 127) / 128` → `[1, 30]` probabilities (`assets/models/vn_dishes.txt`) | `tools/food_model/train.py:48-55` |
| Dataset & Split | `30vn-food-clean` (`1f2345a2...`): `15.545` train + `1.728` calibration (10%, seed `42`) + `3.699` test | `tools/food_model/README.md:5-9`, `train.py:93` |
| Thuật toán huấn luyện | `LogisticRegression(C=0.08, solver='lbfgs', max_iter=350, tol=1e-5)` + temperature scaling | `tools/food_model/train.py:94-101` |
| Cảnh báo hội tụ | L-BFGS **dừng ở giới hạn `350` vòng trước khi đạt ngưỡng hội tụ** | `tools/food_model/README.md:9` |
| Top-1 / Top-3 ghi nhận | **`73,64%`** / **`89,65%`** trên `3.699` ảnh test (từ cached embeddings) | `tools/food_model/README.md:9` |
| Kiểm tra sai lệch export | So sánh 32 ảnh test (`2` shard × `16`), `atol = 0.0001` | `tools/food_model/train.py:148-153` |
| Ngưỡng hiển thị client | `top1 >= 0.55` và `top1 - top2 >= 0.15` (`hasClearLead` — là **configuration**, không phải accuracy) | `lib/services/vietnamese_food_classifier.dart:102-106` |
| Trạng thái tái lập | `partially_reproducible` — có đủ script `prepare.py`/`train.py`, SHA-256 khớp, **nhưng `build/vntrain/metrics.json`, confusion matrix và per-class F1 không được commit** | `tools/food_model/README.md` |

## 2. Mô hình `front_lever_form.tflite` (Phân loại form Front Lever)

| Thuộc tính | Giá trị xác minh | Nguồn truy vết |
|---|---|---|
| Đường dẫn & kích thước | `assets/models/front_lever_form.tflite` · **`14.424` bytes** | `dataset_integrity_audit.py` |
| Header & SHA-256 | `TFL3` · **`d280fe64f7da677f65fdbc9d81ef0bdd5a4f386db45a7c7c19296c093f3c75b0`** | `dataset_integrity_audit.py` |
| Input / Output | `[1, 12]` float32 (`features12`) → `[1, 5]` (Softmax normalization) | `lib/features/pose_vision/services/form_evaluator.dart:64-150` |
| 5 nhãn đầu ra | `0: correct (Chuẩn form)`, `1: legs_too_high (Chân cao)`, `2: legs_too_low (Chân thấp)`, `3: bent_arms (Cong tay)`, `4: hip_sag (Không gồng bụng)` | `form_evaluator.dart:69-83` |
| Làm mượt & ngưỡng | Ring buffer `5` frame, `minGoodConfidence = 0.55` (**configuration**) | `form_evaluator.dart:54-56` |
| Fallback | Tự fallback rule sinh cơ học nếu không nạp được thư viện native TFLite | `form_evaluator.dart:200-226` |
| Chỉ số accuracy / F1 / dataset | **`not_available`** — không có script train, dataset split, hay log eval trên `ssiic-2026` | Kiểm tra toàn nhánh `153b23f` |

## 3. `PoseAnalyzer` (Google ML Kit Pose + Heuristic)

Xác minh trực tiếp từ `lib/features/pose_vision/services/pose_analyzer.dart` (`2b1ddd6`) — toàn bộ là **`configuration`**:
- Chung: `emaAlpha = 0.4`, `minLikelihood = 0.5`, tự chọn bên trái/phải có độ tin cậy cao hơn.
- **Push-up:** `down < 85°` (2 frame liên tiếp) → `up > 155°`.
- **Squat:** `down < 95°` (2 frame liên tiếp) → `up > 160°`, `attempt = 140°`.
- **Pull-up:** `up < 75°` (2 frame, hoặc `noseAboveWrist`) → `down > 155°`.
- **Plank:** `bodyLine >= 155°`, `horizonTilt <= 28°`.
- **Front Lever:** `minElbow = 155°`, `minBodyLine = 155°`, `maxHorizonTilt = 15°`.
- Có bổ sung `pose_voice_coach.dart` (`2b1ddd6`); chưa có benchmark độ trễ/FPS hay tỷ lệ đếm sai rep trên video người thật.

## 4. `PpgAnalyzer` (Nhịp tim & HRV qua camera)

- Thuật toán: nội suy `30 Hz` → lọc thông dải (trừ moving average) → tự tương quan → dò đỉnh có nội suy parabol → loại khoảng cách bất thường → BPM & RMSSD (`lib/utils/ppg_analyzer.dart`, `fd7308e`).
- Kiểm thử hiện có (`test/ppg_analyzer_test.dart`): **`synthetic_test`** trên sóng mạch giả lập (xem `data/ppg_metrics.csv`). Chưa có kiểm định với thiết bị tham chiếu y tế (pulse oximeter / ECG).

## 5. Health Rule Engine & RAG Tri thức Y khoa

- `assets/health/health_rules.json`: `32` rule, `evaluation.strategy = "first_match"`, `20` nguồn chính thức/bản đăng lại.
- `assets/health/health_knowledge.json`: `46` chunk trích dẫn nguồn (`2.0-draft`, khớp `rule_set_version: "1.1-draft"`).
- Ràng buộc an toàn (cập nhật Batch 4 / `6b1fde7`): cổng sinh hiệu nguy cấp trong `health_coach_engine.dart` chạy trước và độc lập với từ khóa (chặn gọi LLM với `BP-01`, `GLU-01`, `GLU-02`); chỉ gửi tối đa `3` đoạn RAG ngắn (`<= 1.500` ký tự) và chỉ gắn trích dẫn `sources` thực sự gửi đi; phía Worker (`gemini.ts`) cô lập `dataSummary` trong thẻ `<user_health_context>` chống prompt injection.
- Trạng thái thẩm định lâm sàng: **chưa được bác sĩ/chuyên gia y khoa xác nhận** (`draft`).
