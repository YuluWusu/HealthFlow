# 06 — Tóm tắt cho Trình bày SSIIC 2026 Final

- **Nhánh & Commit:** `ssiic-2026` (`153b23f`) · **Phiên bản app:** `3.0.0+12` (SQLite `v5`)

## Các con số có thể trình bày trung thực

| Hạng mục | Con số | Phân loại bằng chứng |
|---|---|---|
| Nhận diện món Việt offline (`vn_food_lite0_v1.tflite`) | `30` món · `13,0 MiB` · Top-1 `73,64%` / Top-3 `89,65%` (ghi nhận trên `3.699` ảnh test) | Documented eval (chưa commit raw `metrics.json`) |
| Mô hình Front Lever (`front_lever_form.tflite`) | `14,4 KB` · `[1, 12] → [1, 5]` · 5 nhãn | Đặc tả & artifact (`TFL3` hợp lệ; chưa có metrics) |
| Kho dữ liệu dinh dưỡng offline | `1.000` món Việt · `63` công thức · `57` nguyên liệu | Đã kiểm toán tự động (`1` ngoại lệ `vn-0896`) |
| Kho tri thức sức khỏe RAG | `46` mục · `32` rule · `20` nguồn (5 tổ chức) | Đã kiểm toán chéo URL (`draft`, cần bác sĩ duyệt) |
| Danh mục Calisthenics | `109` bài · `11` cây kỹ năng · `66` bậc · `9` giáo án | Tài sản ứng dụng (`0` lỗi `exerciseId`) |
| Độ phủ kiểm thử tự động (tĩnh) | `60` file Dart (`546` test) + `11` Worker + `7` Firestore rules + `2` proxy Node + `7` Web Portal = `573` test tĩnh | Đếm tĩnh (chưa chạy runtime trên host này) |

## Điều **không** nên tuyên bố trên slide
- Không nêu `accuracy`/`F1`/`FPS` cho `front_lever_form.tflite` hay `PoseAnalyzer` khi chưa có log đo thực tế.
- Không gọi test PPG giả lập (`±2 BPM`) là sai số đo camera trên người thật.
- Không gọi `vn_food_lite0_v1.tflite` là công cụ ước lượng calo/khẩu phần (mô hình chỉ gợi ý **tên món**).
- Không nêu kết quả khảo sát SUS (ngoài phạm vi hồ sơ này).
