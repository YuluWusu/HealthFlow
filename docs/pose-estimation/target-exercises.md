# Target Exercises — HealthFlow Human Pose Estimation

> **Branch nguồn:** `feat/pose-estimation` (từ `origin/ssiic-2026`)
> **Tài liệu đối chiếu:**
> - [exercise_catalog_source.dart](../../lib/data/exercise_catalog_source.dart)
> - [calisthenics_catalog.dart](../../lib/data/calisthenics_catalog.dart)
> - [pose_metrics.dart](../../lib/features/pose_vision/models/pose_metrics.dart)

## 1. Nhóm bài tập đang có trong AI Coach (`PoseExerciseType`)

Hiện tại module mobile `lib/features/pose_vision/` đã định nghĩa 2 bài tập trong `PoseExerciseType`:

| `PoseExerciseType` | `id` | Tên hiển thị | Nhóm | Loại đánh giá | Bộ đánh giá hiện có |
|---|---|---|---|---|---|
| `pushup` | `ai_pose_pushup` | Hít đất (Push-up) | Hít đất & Dip (Push) | Đếm rep (`UP` / `DOWN`) | `PlaceholderFormEvaluator` + rule góc khuỷu tay (`< 85°` → `> 155°`) |
| `frontLever` | `ai_pose_front_lever` | Front Lever | Kỹ năng (Static Hold) | Giữ tĩnh (`HOLD`) | `TfliteFrontLeverEvaluator` (`assets/models/front_lever_form.tflite`, 5 nhãn) |

## 2. Danh mục bài tập mục tiêu cho Benchmark Phase 1

Đối chiếu từ 4 trụ cột trong `ExerciseCatalogSource.forWorkout` (`lib/data/exercise_catalog_source.dart`) và `CalisthenicsCatalog.prDefinitions` (`lib/data/calisthenics_catalog.dart`), danh sách bài tập ưu tiên đánh giá pose gồm:

| Nhóm tư thế | ID trong Catalog | Tên bài tập | Pha chuyển động cần quan sát | Góc camera ưu tiên | Giới hạn 1 góc camera |
|---|---|---|---|---|---|
| Chống đẩy (`Push`) | `pushups`, `wide_pushups`, `diamond_pushup` | Chống đẩy cơ bản, Rộng tay, Kim cương | Bắt đầu (plank thẳng) → Hạ (`DOWN`) → Điểm thấp → Đẩy lên (`UP`) → Lockout | Góc bên (`side`) hoặc chéo `45°` | Góc chính diện (`front`) che mất độ võng lưng/hông; góc bên thuần có thể che tay phía xa và che độ rộng hai tay (`wide` vs `diamond`). |
| Treo/Xà tĩnh (`Static Hold`) | `front_lever` (trong `CalisthenicsCatalog`) | Front Lever | Chuẩn bị treo xà → Kéo vào tư thế ngang (`HOLD`) → Thoát thế | Góc bên (`side`) | Góc chính diện không đo được `horizonTiltAngle` và `hip_sag_ratio`. |
| Kéo xà (`Pull`) | `strict_pullup`, `australian_pullup` | Kéo xà chuẩn, Australian Pull-up | Treo duỗi tay → Kéo lên → Cằm qua xà (đỉnh) → Hạ xuống | Góc sau/chéo `45°` hoặc bên (`side`) | Xà và tay dễ gây che khuất (occlusion) đầu/vai ở đỉnh rep; góc bên thuần che một bên vai. |
| Xà kép (`Dip`) | `parallel_bar_dip` | Dip xà kép | Treo thẳng tay trên xà → Hạ xuống (khuỷu ≤ 90°) → Đẩy lên lockout | Góc bên (`side`) hoặc chéo `45°` | Thanh xà kép song song che khuất cổ tay/cẳng tay ở pha xuống sâu. |
| Đứng / Tập chân (`Legs`) | `squat`, `lunges` | Squat, Chùng chân | Đứng thẳng → Hạ hông xuống → Đáy squat → Đứng lên | Chéo `45°` (kiểm tra cả độ sâu & gối) + chính diện (`front`) | Góc bên thuần không thấy đầu gối sụp vào trong (knee valgus); góc chính diện khó đo độ sâu hông so với gối. |
| Giữ thân ngang (`Core`) | `plank` | Plank | Setup → Giữ đường thẳng Vai–Hông–Cổ chân (`HOLD`) → Kết thúc | Góc bên (`side`) | Góc chính diện không quan sát được độ võng lưng/nâng hông. |

## 3. Quy tắc phạm vi cho Phase 1

- Không lấy ảnh minh họa `kUnifiedWorkoutImage` hay nội dung text hướng dẫn trong `ExerciseCatalogSource` làm dữ liệu pose.
- Mỗi bài tập khi thu thập dữ liệu benchmark cần gắn nhãn rõ `exercise_id`, `movement_phase` và `camera_view` (`front`, `side`, `oblique_45`).
- Các bài đòi hỏi đánh giá đối xứng trái–phải lẫn độ sâu trước–sau (như `squat`, `pushups`) **bắt buộc** ghi nhận rõ giới hạn khi chỉ dùng một góc camera trong báo cáo so sánh.
