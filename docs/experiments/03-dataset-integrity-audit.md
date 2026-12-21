# 03 — Kiểm toán Toàn vẹn & Chất lượng Dữ liệu

- **Commit kiểm toán:** `d18f67c` (`ssiic-2026`)
- **Tái lập bằng:** `python tools/experiments/dataset_integrity_audit.py`

## 1. Bảng tổng hợp các tập dữ liệu trong repo

| Tập dữ liệu | Vị trí | Loại | Số bản ghi | Trùng lặp | Null trường cốt lõi | Ngoại lệ Atwater (`>30 kcal & >25%`) |
|---|---|---|---:|---:|---:|---:|
| Món ăn Việt offline | `assets/data/vn_foods.json` | Dữ liệu ứng dụng | `1.000` | `0` ID / `0` tên | `0` (8 trường) | **`1` (`vn-0896`)** |
| Công thức Smart Meal | `assets/data/smart_recipes.json` | Dữ liệu ứng dụng | `63` | `0` ID / `0` tiêu đề | `0` (7 trường) | `0` |
| Nguyên liệu | `assets/data/ingredients.json` | Dữ liệu ứng dụng | `57` | `0` ID | `0` (5 trường) | `0` |
| Từ vựng nhận diện món Việt | `assets/models/vn_dishes.txt` | Nhãn mô hình AI | `30` | `0` nhãn | `0` dòng trống | N/A |
| Tri thức y khoa RAG | `assets/health/health_knowledge.json` | Tri thức trích dẫn | `46` | `0` ID / `0` text | `46` `page=null`, `10` `pub_date=null` | N/A |
| Luật & nguồn y khoa | `assets/health/health_rules.json` / `health_sources.json` | Luật + registry | `32` rule / `20` nguồn | `0` lệch URL | `7` nguồn chưa ghi ngày xuất bản | N/A |
| Danh mục Calisthenics | `web/portal/public/data/calisthenics_catalog.json` | Tài sản UI (không phải CV dataset) | `109` bài / `11` cây / `66` bậc / `9` giáo án | `0` lỗi `exerciseId` | `86/109` có ảnh riêng | N/A |

## 2. Phát hiện cụ thể về chất lượng dữ liệu

### 2.1. Ngoại lệ năng lượng trong `assets/data/vn_foods.json`
- **`vn-0896` — *Cacao Nóng Sữa Đặc*** (nhóm *Sữa hạt & Dinh dưỡng*):
  - Giá trị ghi nhận: **`163 kcal`**
  - Thành phần đa lượng: `protein = 6,8 g`, `carbs = 31,2 g`, `fat = 5,8 g`
  - Ước tính Atwater (`4P + 4C + 9F`): **`204,2 kcal`** (chênh lệch **`-41,2 kcal`**, khoảng **`-25,3%`**).
  - **Khuyến nghị:** kiểm tra lại nguồn dinh dưỡng gốc của `vn-0896` (có thể do nhầm khẩu phần hoặc tính sai calo từ sữa đặc).

### 2.2. Nguồn & giấy phép của bộ ảnh `30vn-food-clean` (huấn luyện `vn_food_lite0_v1.tflite`)
- **Nguồn:** `https://huggingface.co/datasets/jeandeanny/30vn-food-clean/tree/1f2345a2a582ab0a6fb41937e6f678d1aec1678d` (bản lọc trùng của *30VNFoods: A Dataset for Vietnamese Foods Recognition*, COMNETSAT 2021).
- **Giấy phép:** MIT (`tools/food_model/LICENSE-dataset.txt`, Copyright 2021 Quan Dang); mô hình gốc EfficientNet-Lite0 dùng Apache-2.0 (`tools/food_model/LICENSE-base.txt`).
- **Split:** `15.545` train / `1.728` calibration / `3.699` test (chưa commit dữ liệu ảnh gốc vào Git; `prepare.py` kiểm tra checksum SHA-256 từng file parquet khi tải về).
- **Hạn chế:** chưa có kiểm toán rò rỉ dữ liệu cấp người chụp/món trùng giữa train và test ngay trong repo, chưa có phân bố số ảnh theo từng lớp trong 30 món.

### 2.3. Tri thức y khoa (`assets/health/`)
- Phân bố `verification_status` trên `46` chunk:
  - `verified_official`: `25`
  - `verified_official_date_not_captured`: `10`
  - `verified_official_abstract_and_tables_check_full_pdf`: `6`
  - `verified_secondary_republication_needs_official_pdf`: `3` (`BYT-01`, `BYT-06`)
  - `verified_secondary_republication_check_superseding_and_same_number_2021`: `1` (`BYT-02`)
  - `verified_official_check_superseding_status`: `1` (`BYT-05`)
- Trung thực về số trang (`page: null` cho `46/46` chunk — không bịa số trang PDF).

### 2.4. Bộ dữ liệu cho `front_lever_form.tflite`
- **Không có trong `ssiic-2026`.** Không thể đánh giá tính đại diện, phân bố lớp, rò rỉ subject-level, hay chất lượng gán nhãn.
