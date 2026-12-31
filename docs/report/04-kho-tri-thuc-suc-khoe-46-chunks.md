# 04 — Kho Tri thức Sức khỏe (46 Chunks / 20 Nguồn / 32 Rules)

## 1. Cấu trúc dữ liệu và phiên bản

Hệ thống tư vấn sức khỏe offline/RAG sử dụng 3 tệp JSON được đóng gói trực tiếp trong ứng dụng và đối chiếu chéo tự động bằng [dataset_integrity_audit.py](../../tools/experiments/dataset_integrity_audit.py):

| Tệp | Phiên bản | Quy mô | Vai trò |
|---|---|---:|---|
| [health_knowledge.json](../../assets/health/health_knowledge.json) | `2.0-draft` | **`46` chunks** | Đoạn tri thức có trích dẫn nguồn, gắn `metric` và `rule_ids` (`0` trùng ID/text) |
| [health_rules.json](../../assets/health/health_rules.json) | `1.1-draft` | **`32` rules** | Bộ luật đánh giá theo chiến lược `first_match` |
| [health_sources.json](../../assets/health/health_sources.json) | — | **`20` nguồn** | Registry tài liệu gốc từ `5` tổ chức (`0` lệch URL với `health_rules.json`) |

## 2. Phân bố theo 7 chỉ số sức khỏe

Số liệu truy vết từ báo cáo kiểm toán [health-knowledge-source-audit.md](../health-knowledge-source-audit.md) (giữ nguyên qua commit `153b23f`):

| Chỉ số (`metric`) | Số chunk | Ví dụ nội dung cốt lõi |
|---|---:|---|
| `blood_pressure` | `9` | Ngưỡng phân loại Bộ Y tế/WHO vs AHA/ACC, huyết áp tại nhà (`>=135/85`), cảnh báo nặng `BP-01`, quy trình đo đúng |
| `blood_glucose` | `9` | Ngưỡng lúc đói ADA 2026, hạ đường huyết mức 1/2/3 (`GLU-01`/`GLU-02`), OGTT & A1C |
| `steps` | `8` | Khuyến nghị vận động người trưởng thành WHO/CDC, đo cường độ vận động |
| `sleep` | `7` | Thời lượng và chất lượng giấc ngủ CDC, nguy cơ thiếu ngủ, vệ sinh giấc ngủ |
| `heart_rate` | `6` | Nhịp tim nghỉ bình thường AHA, yếu tố thuốc, dấu hiệu cần đi khám/cấp cứu |
| `bmi` | `5` | Phân biệt ngưỡng BMI châu Á (Bộ Y tế) và toàn cầu (WHO), hạn chế của BMI, vòng eo CDC |
| `weight` | `2` | Giới hạn cân nặng đơn lẻ, lợi ích giảm cân khiêm tốn 5–10% |
| **Tổng cộng** | **`46`** | **`0` trùng ID · `0` trùng text** |

## 3. Phân bố theo 5 tổ chức phát hành

| Tổ chức | Số nguồn đăng ký | Số chunk tham chiếu | Ví dụ văn bản tiêu biểu |
|---|---:|---:|---|
| **Bộ Y tế (Việt Nam)** | `4` | `5` | QĐ `1983/QĐ-BYT` (2026), QĐ `2892/QĐ-BYT` (2022), QĐ `5904/QĐ-BYT` (2019), QĐ `3192/QĐ-BYT` (2010) |
| **WHO** | `5` | `13` | Hypertension, Obesity and overweight, Physical activity, Diabetes, WHO guidelines 2020 |
| **ADA (American Diabetes Association)** | `2` | `6` | Standards of Care in Diabetes—2026 (Section 2 & Section 6) |
| **AHA (American Heart Association)** | `4` | `9` | All About Heart Rate, Low Blood Pressure, Understanding BP Readings, Home BP Monitoring |
| **CDC** | `5` | `13` | About Sleep, Prevent High Blood Pressure, Adult Activity, Assessing Weight, Diabetes Testing |
| **Tổng cộng** | **`20`** | **`46`** | **`0` lệch URL chéo giữa 3 tệp JSON** |

## 4. Trạng thái kiểm chứng nguồn

Toàn bộ `46` chunk được gắn nhãn `verification_status` minh bạch (không bịa số trang PDF: `page = null` cho `46/46` chunk; `publication_date = null` cho `10` chunk từ trang web không ghi rõ ngày):

| Trạng thái (`verification_status`) | Số chunk | Ý nghĩa / Hành động cần làm |
|---|---:|---|
| `verified_official` | `25` | Đã đối chiếu trực tiếp trang chính thức của tổ chức |
| `verified_official_date_not_captured` | `10` | Trang chính thức hợp lệ nhưng chưa ghi nhận ngày xuất bản |
| `verified_official_abstract_and_tables_check_full_pdf` | `6` | Đối chiếu abstract/bảng ADA 2026; cần kiểm tra bản PDF đầy đủ |
| `verified_secondary_republication_needs_official_pdf` | `3` | Văn bản Bộ Y tế (`BYT-01`, `BYT-06`) qua `thuvienphapluat.vn`; cần đối chiếu PDF gốc |
| `verified_secondary_republication_check_superseding_and_same_number_2021` | `1` | `BYT-02` (QĐ `5904/QĐ-BYT` 2019); cần rà hiệu lực thay thế |
| `verified_official_check_superseding_status` | `1` | `BYT-05` (`kcb.vn`, 2010); cần kiểm tra văn bản thay thế mới hơn |

## 5. Tích hợp RAG & cổng an toàn trong `HealthCoachEngine`

1. **Ưu tiên an toàn cục bộ:** [health_coach_engine.dart](../../lib/services/health_coach_engine.dart) điều phối qua `HolisticHealthCoachOrchestrator` — luôn tạo câu trả lời cục bộ trước (`LocalHolisticCoachEngine`, hoạt động 100% offline).
2. **Cổng sinh hiệu nguy cấp (Batch 4):** kiểm tra ngưỡng nguy hiểm (`BP-01`, `GLU-01`, `GLU-02`) chạy **trước và độc lập** với từ khóa câu hỏi; nếu chạm ngưỡng nguy cấp sẽ chặn gọi LLM và hiển thị khuyến nghị an toàn tức thì (gồm gọi cấp cứu 115 khi có dấu hiệu đe dọa tính mạng).
3. **Ngân sách ngữ cảnh & trung thực trích dẫn:** khi được phép gọi Cloud, hệ thống chỉ gửi tối đa **`3` đoạn RAG ngắn (`<= 1.500` ký tự)** và chỉ hiển thị danh sách `sources` cho **những đoạn thực sự đã gửi vào prompt** (tránh gắn nhãn Bộ Y tế / WHO giả khi không dùng đến).
4. **Phòng thủ prompt injection:** phía Worker ([gemini.ts](../../workers/healthflow-api/src/routes/gemini.ts)) đặt toàn bộ ngữ cảnh sức khỏe và RAG trong thẻ `<user_health_context>`.

## 6. Giới hạn y khoa bắt buộc nêu rõ

- Cả kho tri thức (`2.0-draft`) lẫn bộ luật (`1.1-draft`) **chưa được bác sĩ thẩm định lâm sàng**.
- Mọi nội dung trong ứng dụng và báo cáo chỉ phục vụ **tham khảo giáo dục**, không dùng cho chẩn đoán, kê đơn hay thay thế tư vấn y tế chuyên môn.
