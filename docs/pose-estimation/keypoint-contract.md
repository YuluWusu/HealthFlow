# Keypoint Contract — MediaPipe 33 ↔ COCO 17 & `features12`

> **Mục tiêu:** Đảm bảo so sánh công bằng giữa **MediaPipe Pose Landmarker / Google ML Kit (33 landmarks)** và **Ultralytics YOLOv8-Pose / YOLO26-Pose (17 COCO keypoints)**, đồng thời giữ tương thích 1-1 với vector `features12` của [pose_analyzer.dart](../../lib/features/pose_vision/services/pose_analyzer.dart).

## 1. Hệ tọa độ và chuẩn hóa

- **Hệ tọa độ chuẩn chung:** Ảnh 2D chuẩn hóa `(x, y) ∈ [0.0, 1.0] × [0.0, 1.0]`, gốc `(0, 0)` ở góc **trên–trái**, `x` tăng sang phải, `y` tăng xuống dưới.
- **Quy đổi từ pixel:** Nếu model trả tọa độ pixel `(px, py)` trên ảnh kích thước `(W, H)` (`W > 0, H > 0`), chuẩn hóa thành `x = px / W`, `y = py / H`.
- **World 3D landmarks (chỉ MediaPipe):** Có thể lưu kèm `z_world` để phân tích chuyên sâu, nhưng **không dùng trong cross-model accuracy metric** vì YOLO Pose mặc định chỉ xuất 2D image keypoints.

## 2. Bảng ánh xạ 33 MediaPipe Landmarks ↔ 17 COCO Keypoints

### 2.1. 17 Keypoints có ánh xạ tương đương (COCO 17 ↔ MediaPipe 33)

| COCO Idx | Tên chuẩn (`canonical_name`) | MediaPipe Idx | MediaPipe / ML Kit Name | Thuộc Common 12 Body Subset |
|---:|---|---:|---|---|
| 0 | `nose` | 0 | `nose` | Không (mặt) |
| 1 | `left_eye` | 2 | `leftEye` | Không (mặt) |
| 2 | `right_eye` | 5 | `rightEye` | Không (mặt) |
| 3 | `left_ear` | 7 | `leftEar` | Không (mặt) |
| 4 | `right_ear` | 8 | `rightEar` | Không (mặt) |
| 5 | `left_shoulder` | 11 | `leftShoulder` | **Có** |
| 6 | `right_shoulder` | 12 | `rightShoulder` | **Có** |
| 7 | `left_elbow` | 13 | `leftElbow` | **Có** |
| 8 | `right_elbow` | 14 | `rightElbow` | **Có** |
| 9 | `left_wrist` | 15 | `leftWrist` | **Có** |
| 10 | `right_wrist` | 16 | `rightWrist` | **Có** |
| 11 | `left_hip` | 23 | `leftHip` | **Có** |
| 12 | `right_hip` | 24 | `rightHip` | **Có** |
| 13 | `left_knee` | 25 | `leftKnee` | **Có** |
| 14 | `right_knee` | 26 | `rightKnee` | **Có** |
| 15 | `left_ankle` | 27 | `leftAnkle` | **Có** |
| 16 | `right_ankle` | 28 | `rightAnkle` | **Có** |

### 2.2. 16 MediaPipe Landmarks không có tương đương trong COCO 17

Các điểm sau bị loại khỏi phép so sánh cross-model trực tiếp (chỉ đánh giá riêng nếu cần phân tích bàn tay/bàn chân):
- Mặt chi tiết: `1 leftEyeInner`, `3 leftEyeOuter`, `4 rightEyeInner`, `6 rightEyeOuter`, `9 leftMouth`, `10 rightMouth`
- Ngón tay: `17 leftPinky`, `18 rightPinky`, `19 leftIndex`, `20 rightIndex`, `21 leftThumb`, `22 rightThumb`
- Gót & mũi chân: `29 leftHeel`, `30 rightHeel`, `31 leftFootIndex`, `32 rightFootIndex` *(lưu ý: `PosePainter` trên mobile hiện có vẽ `leftHeel`/`leftFootIndex`, nhưng YOLO Pose 17 keypoints không có các điểm này)*.

## 3. Quy tắc Visibility, Occlusion và Confidence

- **Ngưỡng tin cậy mặc định (`min_confidence`):** `0.5` (khớp `PoseAnalyzer.minLikelihood = 0.5` trong `pose_analyzer.dart`).
- **Trạng thái Visibility chuẩn hóa (theo quy ước COCO + trạng thái suy luận):**
  - `0`: Không có nhãn / ngoài khung hình / bị che khuất hoàn toàn (không tính vào tử số/mẫu số độ chính xác keypoint nếu ground truth là `0`).
  - `1`: Bị che khuất một phần nhưng vẫn ước lượng được vị trí (occluded).
  - `2`: Nhìn thấy rõ (visible).
- **Quy tắc xử lý dự đoán:**
  - Nếu keypoint có `confidence < min_confidence` hoặc tọa độ nằm ngoài `[0.0, 1.0]` (sai số biên cho phép nếu chưa clamp): đánh dấu `visible = false`, coi là **missed keypoint** khi tính tỷ lệ phát hiện keypoint.
  - Khi người bị mất toàn bộ hoặc `persons` rỗng: tính là **missed pose** (không nội suy ẩn khi đánh giá độ chính xác model thô).

## 4. Hợp đồng 12 đặc trưng (`features12`) cho Form Classifier

Khớp 1-1 với `PoseAnalyzer.extractFeatures12` và `front_lever_form.tflite` (`[1, 12]` float32):

| Index | Tên đặc trưng | Định nghĩa góc / tỷ lệ | Khoảng giá trị |
|---:|---|---|---|
| 0 | `elbow_l` | Góc `(left_shoulder, left_elbow, left_wrist) / 180°` | `[0.0, 1.0]` |
| 1 | `elbow_r` | Góc `(right_shoulder, right_elbow, right_wrist) / 180°` | `[0.0, 1.0]` |
| 2 | `shoulder_l` | Góc `(left_elbow, left_shoulder, left_hip) / 180°` | `[0.0, 1.0]` |
| 3 | `shoulder_r` | Góc `(right_elbow, right_shoulder, right_hip) / 180°` | `[0.0, 1.0]` |
| 4 | `hip_l` | Góc `(left_shoulder, left_hip, left_ankle) / 180°` | `[0.0, 1.0]` |
| 5 | `hip_r` | Góc `(right_shoulder, right_hip, right_ankle) / 180°` | `[0.0, 1.0]` |
| 6 | `knee_l` | Góc `(left_hip, left_knee, left_ankle) / 180°` | `[0.0, 1.0]` |
| 7 | `knee_r` | Góc `(right_hip, right_knee, right_ankle) / 180°` | `[0.0, 1.0]` |
| 8 | `torso_tilt_sin` | `(hip.y - sh.y) / (dist(hip, sh) + 1e-6)` | `[-1.0, 1.0]` |
| 9 | `leg_tilt_sin` | `(ankle.y - hip.y) / (dist(ankle, hip) + 1e-6)` | `[-1.0, 1.0]` |
| 10 | `body_tilt_sin` | `(ankle.y - sh.y) / (dist(ankle, sh) + 1e-6)` | `[-1.0, 1.0]` |
| 11 | `hip_sag_ratio` | `(hip.y - (sh.y + ankle.y)/2) / (dist(ankle, sh) + 1e-6)` | `[-1.0, 1.0]` |

*Quy tắc đối xứng fallback:* Nếu chỉ một bên (trái hoặc phải) đủ `min_confidence` cho một cặp khớp (`0..7`), sao chép giá trị bên đủ tin cậy sang bên còn lại. Nếu cả hai bên đều dưới ngưỡng, dùng tọa độ thô nếu tồn tại, ngược lại trả `0.0`.
