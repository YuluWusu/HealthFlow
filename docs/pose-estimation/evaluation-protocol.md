# Evaluation Protocol — HealthFlow Human Pose Estimation

> **Nguyên tắc:** Mọi tiêu chí và công thức đánh giá được chốt tại đây **trước** khi chạy benchmark Phase 1. Không dùng số liệu COCO mAP của nhà cung cấp thay cho benchmark trên tập bài tập HealthFlow.

## 1. Các phương án được so sánh

1. **MediaPipe Pose Landmarker** (`lite` / `full` / `heavy` hoặc Google ML Kit Pose Detection `base` đang chạy trên mobile).
2. **Ultralytics YOLOv8-Pose** (ví dụ `yolov8n-pose` / `yolov8s-pose`).
3. **Ultralytics YOLO26-Pose** (ví dụ `yolo26n-pose` / `yolo26s-pose`).
4. **Form Classifier (khi đánh giá phân loại tư thế):** `front_lever_form.tflite` (`[1, 12] -> [1, 5]`) trên vector `features12` trích từ từng pose backbone.

Tất cả model phải chạy trên **cùng test set độc lập**, tách split theo `subject_id` / `session_id` để tránh rò rỉ frame liền kề giữa train/val và test.

## 2. Bộ Metric đánh giá chuẩn

### 2.1. Keypoint Accuracy (trên Common 12 Body Subset hoặc COCO 17)
- **PCK@$\alpha$ (Percentage of Correct Keypoints):** Với $\alpha \in \{0.05, 0.10, 0.20\}$:
  - Khoảng cách chuẩn hóa: $d_k / S$, trong đó $d_k = \|\hat{p}_k - p_k\|_2$ là khoảng cách Euclid trên tọa độ ảnh chuẩn hóa `[0, 1]`, và $S$ là kích thước chuẩn hóa của người (khoảng cách trung bình Vai–Hông hoặc $\sqrt{\text{bbox\_w} \times \text{bbox\_h}}$; mặc định trong `pose_eval`: đường chéo/cạnh $\sqrt{w \cdot h}$ của bbox ground truth, fallback sang chiều dài thân Vai–Hông nếu không có bbox).
  - Chỉ tính trên các keypoint có ground truth `visibility > 0`. Dự đoán bị thiếu hoặc `confidence < min_confidence` tính là **miss** (sai).
- **OKS (Object Keypoint Similarity):**
  $$\text{OKS} = \frac{\sum_k \exp\left(-\frac{d_k^2}{2 s^2 \kappa_k^2}\right) \cdot \delta(v_k > 0)}{\sum_k \delta(v_k > 0)}$$
  với $s^2$ là diện tích bbox ground truth trong tọa độ chuẩn hóa và $\kappa_k = 2 \sigma_k$ theo chuẩn COCO keypoint sigmas. Keypoint dự đoán bị thiếu hoặc dưới ngưỡng confidence đóng góp `0` vào tử số (vẫn giữ ở mẫu số).

### 2.2. Detection & Visibility
- **Pose Detection Rate:** Tỷ lệ frame có người hợp lệ mà model phát hiện được đúng pose khớp IoU/OKS tối thiểu.
- **Keypoint Recall (Visible Rate):** Tỷ lệ keypoint có `gt.visibility > 0` được model dự đoán với `confidence >= min_confidence` và nằm trong khung hình `[0, 1]`.

### 2.3. Temporal Stability (trên Video)
- **Mean Landmark Jitter:** Độ dịch chuyển trung bình khung hình-kế-tiếp $\frac{1}{N}\sum \|p_{t,k} - p_{t-1,k}\|_2$ chuẩn hóa theo kích thước người (hoặc trên tập đứng yên `plank`/`front_lever` hold) và tỷ lệ **flicker** (số lần keypoint chuyển trạng thái `visible <-> missing` giữa hai frame liên tiếp).

### 2.4. Performance & Deployment (Tách riêng Offline vs Mobile)
- **Warm-up:** Bỏ qua ít nhất `10` frame / `5` ảnh đầu tiên trước khi bắt đầu tính latency.
- **Latency (ms/frame):** Báo cáo `mean`, `median (p50)`, `p95` cho cả `model_only` và `end_to_end` (decode + preprocess + inference + postprocess + `extract_features_12`).
- **Throughput (FPS):** `1000.0 / mean_end_to_end_ms` hoặc tổng frame / tổng thời gian video thực chạy trên cùng thiết bị.
- **Tài nguyên & Artifact:** Kích thước file model (`MB`), RAM/CPU/GPU peak, delegate sử dụng (CPU / NNAPI / GPU / CoreML).

## 3. Tiêu chí quyết định Phase 1 (Pretrained Pass/Fail Gate)

> **Lưu ý:** Các ngưỡng cụ thể cần thống nhất cùng team phát triển mobile trước khi mở Benchmark Phase 1; hiện giữ trạng thái `[TBD]` để tránh tự bịa ngưỡng.

| Tiêu chí | Ngưỡng đạt yêu cầu (`Pass`) | Ghi chú |
|---|---|---|
| PCK@0.10 trên Common 12 Keypoints | `[TBD — e.g. >= 0.85]` | Tính riêng từng bài tập và tổng hợp |
| Mean OKS trên Test Set | `[TBD — e.g. >= 0.75]` | So sánh trực tiếp trên cùng test set |
| Keypoint Recall (góc bên / chéo) | `[TBD — e.g. >= 0.90]` | Tách riêng trường hợp che khuất nhẹ |
| Mobile End-to-End FPS (`ResolutionPreset.medium`) | `[TBD — e.g. >= 24 FPS]` | Đo trên thiết bị Android/iOS mục tiêu |
| Mobile Latency `p95` | `[TBD — e.g. <= 45 ms]` | Gồm ML Kit/Pose + `extractFeatures12` + TFLite |
| Dung lượng model đóng gói vào app | `[TBD — e.g. <= 15 MB]` | Tránh phình APK/IPA |

**Quy tắc quyết định:**
- Nếu có ít nhất 1 pretrained model đạt toàn bộ tiêu chí `Pass` và tương thích runtime mobile (`tflite_flutter` / ML Kit / ONNX Mobile) → ghi `phase-1-decision.md` và chuyển thẳng sang **Export & Handover**.
- Nếu không model nào đạt (đặc biệt do lỗi che khuất xà, góc nghiêng calisthenics như `front_lever`, `parallel_bar_dip`) → ghi rõ danh sách lỗi vào `error-analysis.md` và mở **Phase 2 (`ml/pose-model-training`)**.
