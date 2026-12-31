# HealthFlow — Hồ sơ Bằng chứng Thực nghiệm (`ssiic-2026`)

> **Phạm vi kiểm toán:** nhánh **`ssiic-2026`** tại commit **`153b23f`** (bao gồm các PR #34–#51, nâng cấp `v3.0.0+12` và Batch 1–4).  
> **Ngày cập nhật:** `2026-12-31`  
> **Báo cáo đề tài tổng hợp:** Xem [docs/report/README.md](../report/README.md).  
> **Ngoài phạm vi:** Khảo sát khả năng sử dụng **SUS** không thuộc phạm vi phụ trách của hồ sơ này và được bỏ qua (chỉ nêu ghi chú minh bạch). Các nhánh thử nghiệm chưa gộp (như `pose-estimation`) cũng không đưa vào phạm vi.

## Danh mục tài liệu (đánh số thứ tự)

| Tệp | Nội dung |
|---|---|
| [00-README.md](00-README.md) | Mục lục, phân loại bằng chứng và hướng dẫn tái lập |
| [01-consolidated-experimental-report.md](01-consolidated-experimental-report.md) | Báo cáo thực nghiệm tổng hợp (`153b23f`) |
| [02-technical-evaluation.md](02-technical-evaluation.md) | Đánh giá kỹ thuật 2 mô hình AI (`vn_food_lite0_v1`, `front_lever_form`), PoseAnalyzer, PPG, Health Rules/RAG |
| [03-dataset-integrity-audit.md](03-dataset-integrity-audit.md) | Kiểm toán toàn vẹn dữ liệu (`vn_foods.json`, `smart_recipes.json`, `ingredients.json`, `vn_dishes.txt`, `health_*.json`, `calisthenics_catalog.json`) |
| [04-methodology.md](04-methodology.md) | Phương pháp kiểm toán, đặc tả thuật toán và giới hạn môi trường chạy |
| [05-findings-and-limitations.md](05-findings-and-limitations.md) | Phát hiện mới, thay đổi qua PR #34–#41, sai lệch & hạn chế còn tồn tại |
| [06-summary-for-final.md](06-summary-for-final.md) | Tóm tắt ngắn gọn phục vụ trình bày SSIIC 2026 Final |
| [experiment-inventory.csv](experiment-inventory.csv) | Bảng kiểm kê máy đọc (16 cột) cho toàn bộ con số thực nghiệm/đặc tả |
| [data/README.md](data/README.md) | Mô tả `data/ppg_metrics.csv` và `data/pose_metrics.csv` |

## Phân loại bằng chứng

- `real_world`: đo từ dữ liệu thực tế hoặc người dùng thật (chưa có trong `ssiic-2026`).
- `model_evaluation_documented_not_reproduced`: kết quả eval có ghi nhận trong repo (`tools/food_model/README.md`) nhưng chưa commit file raw `metrics.json` và chưa chạy lại trên máy này.
- `synthetic_test`: kiểm thử trên dữ liệu tổng hợp / giả lập (`ppg_analyzer_test.dart`, `pose_analyzer_test.dart`).
- `unit_test`: kiểm thử tự động phần mềm (`test/`, `tests/`, `workers/`, `backend/`).
- `configuration`: ngưỡng/tham số cấu hình hoặc quy tắc nghiệp vụ (không phải độ chính xác đo được).
- `not_available`: chưa có artifact hoặc số liệu trong nhánh `ssiic-2026`.

## Tái lập kiểm toán tĩnh

```bash
python tools/experiments/dataset_integrity_audit.py
python tools/experiments/dataset_integrity_audit.py --json
```
