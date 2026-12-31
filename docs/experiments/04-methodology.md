# 04 — Phương pháp Kiểm toán & Giới hạn Môi trường

## 1. Quy trình kiểm toán trên `ssiic-2026` (`153b23f`)

1. **Rà soát cấu trúc & lịch sử Git:** liệt kê toàn bộ file mô hình (`.tflite`), dữ liệu (`.json`, `.txt`), công cụ huấn luyện (`tools/food_model/`), bộ test (`test/`, `tests/`, `workers/`, `backend/`), và commit SHAs (`git log --first-parent origin/ssiic-2026`).
2. **Xác minh artifact nhị phân:** kiểm tra header `TFL3`, kích thước byte và băm `SHA-256` cho cả 2 mô hình TFLite bằng Python stdlib (`tools/experiments/dataset_integrity_audit.py`).
3. **Kiểm toán chất lượng dữ liệu có cấu trúc:** kiểm tra số bản ghi, trùng ID/tên, trường null/rỗng, giá trị âm, lệch URL chéo giữa 3 file `health_*.json`, và kiểm tra nhất quán năng lượng Atwater (`|kcal - (4P+4C+9F)| > max(30, 25% × kcal)`).
4. **Phân loại bằng chứng nghiêm ngặt:** tách rõ `model_evaluation_documented_not_reproduced`, `synthetic_test`, `unit_test`, `configuration`, và `not_available`.

## 2. Đặc tả thuật toán được kiểm tra

- **Nhận diện món Việt (`VietnameseFoodClassifier`):** EfficientNet-Lite0 đóng băng backbone 1.280 chiều + logistic regression đa lớp + temperature scaling. Chuẩn hóa ảnh RGB `224 × 224` bằng `(x - 127) / 128`.
- **Phân tích PPG (`PpgAnalyzer`):** nội suy tuyến tính về `30 Hz` → trừ moving average → tự tương quan (`lag 10..45`) → dò đỉnh có nội suy parabol → lọc ngoại lai theo median (`0.7×..1.3×`) → BPM & RMSSD.
- **Phân tích tư thế (`PoseAnalyzer` & `TfliteFrontLeverEvaluator`):** Google ML Kit Pose Detection, EMA `alpha = 0.4`, loại landmark `< 0.5`, hysteresis cho Push-up/Squat/Pull-up, ring buffer `5` frame & Softmax normalization cho Front Lever.
- **Health RAG & Rules:** `first_match` trên `32` rule, khớp chính xác `source_id` + `url` trước khi trả chunk tham chiếu; chặn LLM trên `BP-01`, `GLU-01`, `GLU-02`.

## 3. Môi trường & giới hạn thực thi

- **Máy kiểm toán:** Windows host, có Python 3 và Podman (VM `podman-dev` đang tắt); **không cài `flutter`, `dart`, `node`, `npm`, `cf`, `firebase`** trên host.
- **Hệ quả:** các kết quả trong hồ sơ này dựa trên kiểm tra tĩnh, xác minh artifact SHA-256 và script Python; **chưa chạy runtime** `flutter test`, `node --test`, `firebase emulators:exec`, hay huấn luyện lại `vn_food_lite0_v1.tflite` (~5 GB dataset).
- **Lệnh tái lập runtime (khi có đủ toolchain):**
  ```bash
  flutter test
  node --test backend/usda.test.mjs workers/healthflow-api/test/worker.test.ts
  npm test --prefix web/portal
  cd tests/firestore-rules && npm test
  python tools/experiments/dataset_integrity_audit.py
  ```
