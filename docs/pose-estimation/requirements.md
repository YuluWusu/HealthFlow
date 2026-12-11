# Requirements — HealthFlow Human Pose Estimation (Mobile App)

> **Đích triển khai:** Flutter Mobile App (`android` / `ios`) — module `lib/features/pose_vision/`
> **Không thuộc phạm vi:** Không xây dựng Web Lite, backend lưu video hay hệ thống chấm điểm form đa bài tập hoàn chỉnh trong phase spec/eval này.

## 1. Thực tế stack Mobile hiện có trong repository

Kiểm tra từ `pubspec.yaml` và `lib/features/pose_vision/`:
- **Framework:** Flutter SDK (`sdk: ^3.13.2`), ứng dụng `healthcare` v`2.2.0+8`.
- **Camera stream:** `camera: ^0.11.0` (`ResolutionPreset.medium`, xử lý frame thông qua `CameraInputConverter`).
- **Pose Detector hiện hữu:** `google_mlkit_pose_detection: ^1.0.3` (`PoseDetectionMode.stream`, `PoseDetectionModel.base`), trả về tối đa 33 landmarks (cùng tập topology với MediaPipe Pose).
- **On-device Form Classifier hiện hữu:** `tflite_flutter: ^0.12.1` nạp `assets/models/front_lever_form.tflite` (input `[1, 12]` float32, output `[1, 5]` 5 nhãn tư thế Front Lever).

## 2. Yêu cầu đầu vào (Input)

| Chế độ | Mục đích | Yêu cầu định dạng |
|---|---|---|
| Ảnh tĩnh (`image`) | Đánh giá accuracy keypoint trên frame đơn ở Phase 1 / Phase 2 | Ảnh RGB/JPEG/PNG; giữ nguyên aspect ratio gốc khi lưu ground truth. |
| Video đã ghi (`video`) | Đánh giá accuracy theo pha động tác, độ ổn định thời gian (jitter) và throughput | Video MP4/MOV với FPS ổn định (khuyến nghị ≥ 24 FPS); đánh chỉ số `frame_index` và `timestamp_ms` tăng đơn điệu. |
| Camera stream (`live_stream`) | Kiểm thử tích hợp trực tiếp trên app mobile (`LivePoseScreen`) | Luồng `CameraImage` từ `camera` plugin trên Android/iOS (NV21/BGRA8888), xử lý non-blocking (`_isProcessingFrame` guard). |

## 3. Yêu cầu đầu ra tối thiểu (Intermediate Output Contract)

Mọi model được đánh giá (MediaPipe/ML Kit, YOLOv8-Pose, YOLO26-Pose) phải chuẩn hóa output về một định dạng trung gian chung trước khi chấm điểm:
- `frame_index`, `timestamp_ms`
- `image_width`, `image_height`
- Danh sách `persons` (số lượng người phát hiện được), mỗi `person` gồm:
  - `bbox`: `[x1, y1, x2, y2]` chuẩn hóa `[0, 1]` (nếu model có trả về; nếu không thì `null`)
  - `person_confidence`: `0.0..1.0` (nếu có)
  - `keypoints`: dictionary theo tên chuẩn, mỗi điểm gồm `(x, y, confidence, visible)` với `x, y` chuẩn hóa `[0.0, 1.0]`.

## 4. Điều kiện kiểm thử & Thiết bị đích

- **Góc camera:** `side` (chính bên), `front` (chính diện), `oblique_45` (chéo 45°).
- **Khoảng cách & khung hình:** Toàn bộ cơ thể từ đầu đến cổ chân/bàn chân nằm trọn trong khung hình (đặc biệt để tính `bodyLineAngle` và `features12`).
- **Điều kiện môi trường cần bao phủ trong tập test:** Ánh sáng đủ, ánh sáng yếu trong nhà, nền phòng tập/nhà ở có vật cản nhẹ, trang phục tối màu/rộng, chuyển động nhanh (motion blur).
- **Tách biệt môi trường đo hiệu năng:**
  1. **Môi trường đánh giá offline (Python / workstation):** Đo accuracy (PCK/OKS/jitter) và tốc độ tham chiếu cho MediaPipe, YOLOv8-Pose, YOLO26-Pose.
  2. **Môi trường Mobile thật (Android / iOS):** Đo FPS end-to-end (`LivePoseScreen`), thời gian load model TFLite/ML Kit, độ trễ suy luận trên thiết bị tầm trung và cao cấp. **Tuyệt đối không gộp hai bảng số liệu này.**
