# Báo cáo Đề tài HealthFlow v3.0.0+12 (SSIIC 2026)

> **Phiên bản ứng dụng:** `3.0.0+12` ([pubspec.yaml](../../pubspec.yaml)) · **Schema SQLite:** `v5` ([db_conventions.dart](../../lib/data/db/db_conventions.dart))  
> **Nhánh & commit cơ sở:** `ssiic-2026` (`153b23f`) · **Ngày tổng hợp:** `2026-12-31`  
> **Hồ sơ bằng chứng đi kèm:** [docs/experiments/00-README.md](../experiments/00-README.md) · **Khảo sát SUS:** ngoài phạm vi hồ sơ này.

---

## 1. Tóm tắt điều hành

**HealthFlow** là ứng dụng di động đa nền tảng viết bằng Flutter theo kiến trúc **offline-first** (SQLite `v5` cục bộ kết hợp tùy chọn đồng bộ Firebase và proxy Cloudflare Worker), tích hợp ba trụ cột: **Sức khỏe**, **Calisthenics & AI Camera**, và **Dinh dưỡng Việt**.

So với mốc kiểm toán trước (`v2.2.0+8` / `d18f67c`), phiên bản **`3.0.0+12`** (`153b23f`) bổ sung bốn nhóm nâng cấp lớn:

1. **Giao diện & trải nghiệm v3.0.0+12 (`5aa1f22`):** Design System Emerald Glassmorphism (`12` tệp trong `lib/design_system/`), Dark Mode toàn ứng dụng, Vòng tròn chỉ số sức khỏe tùy chỉnh thay cho điểm `/100`, cải tiến `InteractiveTourOverlay`.
2. **Bảo mật, AI Safety & cô lập dữ liệu đa người dùng (`6b1fde7` — Batch 1–4):** `Cloudflare Worker Proxy` (`workers/healthflow-api/`), `firestore.rules` owner-only 11 đường dẫn, `ApiConfig` khóa key thô ở bản Release, SQLite `v5` cô lập `user_id`, cổng sinh hiệu nguy cấp chạy trước từ khóa và cô lập `<user_health_context>` chống prompt injection.
3. **Kho tri thức sức khỏe trích dẫn nguồn (`2.0-draft`):** `46` chunks, `20` nguồn từ `5` tổ chức (Bộ Y tế, WHO, ADA, AHA, CDC), `32` rules (`first_match`, `0` lệch URL), kèm giới hạn chưa thẩm định lâm sàng.
4. **Web Portal & phân phối (`web/portal/`):** Trang tĩnh Bootstrap 5.3 tại `https://yuluwusu.github.io/HealthFlow/` bổ sung trang giới thiệu Sức khỏe (`health/`), Dinh dưỡng Việt (`nutrition/`), tải thông minh qua QR chống lỗi trình duyệt tích hợp (`download.html`), và tự cập nhật QR/`config.js` theo GitHub Release.

---

## 2. Bảng con số cốt lõi (truy vết tại `153b23f`)

| Hạng mục | Giá trị | Nguồn xác minh |
|---|---|---|
| Phiên bản ứng dụng / SQLite | `3.0.0+12` / `v5` (`kDbVersion = 5`) | [pubspec.yaml](../../pubspec.yaml), [db_conventions.dart](../../lib/data/db/db_conventions.dart) |
| Quy mô mã nguồn Flutter | `53` màn hình · `28` service · `12` tệp `lib/design_system/` | Thống kê trực tiếp `lib/` |
| Kho tri thức sức khỏe | `46` chunks · `20` nguồn (`5` tổ chức) · `32` rules | [health_knowledge.json](../../assets/health/health_knowledge.json), [health_rules.json](../../assets/health/health_rules.json), [health_sources.json](../../assets/health/health_sources.json) |
| Dữ liệu dinh dưỡng offline | `1.000` món Việt · `63` công thức · `57` nguyên liệu · `30` lớp món TFLite | [dataset_integrity_audit.py](../../tools/experiments/dataset_integrity_audit.py) |
| Danh mục Calisthenics | `166` bài tập · `16` cây kỹ năng (`12` tĩnh + `4` động, `95` bậc) · `13` giáo án | [calisthenics_catalog.json](../../web/portal/public/data/calisthenics_catalog.json) |
| Mô hình AI trên thiết bị | `vn_food_lite0_v1.tflite` (`13.601.901` B) · `front_lever_form.tflite` (`14.424` B) | Header `TFL3`, SHA-256 trong chương 06 |
| Kiểm thử tự động (đếm tĩnh) | `61` file Dart (`560` test) + `11` Worker + `7` Firestore rules + `2` proxy Node + `7` Web Portal = **`587` test tĩnh** | Chưa chạy toàn bộ suite trên CI/host |

---

## 3. Mục lục báo cáo

| Chương | Tệp | Nội dung chính |
|---|---|---|
| 01 | [01-tong-quan-va-nang-cap-v3.md](./01-tong-quan-va-nang-cap-v3.md) | Bài toán, mục tiêu, ba trụ cột sản phẩm và nâng cấp `v2.2.0+8` → `v3.0.0+12` + Batch 1–4 |
| 02 | [02-kien-truc-he-thong-va-du-lieu.md](./02-kien-truc-he-thong-va-du-lieu.md) | Kiến trúc Offline-first, cấu trúc `lib/`, SQLite `v5` đa người dùng và đồng bộ Firestore |
| 03 | [03-kien-truc-bao-mat.md](./03-kien-truc-bao-mat.md) | Cloudflare Worker Proxy, `firestore.rules`, bảo mật client, AI safety và Android Release |
| 04 | [04-kho-tri-thuc-suc-khoe-46-chunks.md](./04-kho-tri-thuc-suc-khoe-46-chunks.md) | Kho tri thức `46` chunks / `20` nguồn / `32` rules, RAG safety gate và giới hạn `2.0-draft` |
| 05 | [05-web-portal-va-phan-phoi.md](./05-web-portal-va-phan-phoi.md) | Web Portal Bootstrap 5.3, Health/Nutrition showcase, QR `download.html` và CI/CD GitHub Pages |
| 06 | [06-kiem-thu-thuc-nghiem-va-gioi-han.md](./06-kiem-thu-thuc-nghiem-va-gioi-han.md) | Tổng hợp kiểm toán, 2 mô hình TFLite, `587` test tĩnh, hạn chế và hướng phát triển |
| 07 | [07-phu-luc-truy-vet.md](./07-phu-luc-truy-vet.md) | Bảng truy vết file/commit, lệnh tái lập và checklist chống tuyên bố quá mức |

---

## 4. Lệnh xác thực tài liệu báo cáo

```powershell
python tools/experiments/dataset_integrity_audit.py
python -m unittest discover -s tools/report -p "test_*.py" -v
python tools/report/verify_report_v3.py
```
