# 07 — Phụ lục Truy vết, Lệnh Tái lập và Checklist Thuyết trình

## 1. Bảng truy vết tệp nguồn theo từng chương

| Chương | Tệp nguồn chính trong repo |
|---|---|
| `README.md`, `01-` | [pubspec.yaml](../../pubspec.yaml), `lib/design_system/`, `lib/screens/main_screen.dart`, `lib/screens/health_screen.dart`, `lib/widgets/interactive_tour_overlay.dart` |
| `02-` | [db_conventions.dart](../../lib/data/db/db_conventions.dart), [app_database.dart](../../lib/data/db/app_database.dart), `lib/data/db/tables/`, `lib/data/sqflite_nutrition_store.dart`, `lib/data/sqflite_health_store.dart`, `lib/services/sync_service.dart` |
| `03-` | [cloudflare.config.ts](../../workers/healthflow-api/cloudflare.config.ts), [gemini.ts](../../workers/healthflow-api/src/routes/gemini.ts), [workers/healthflow-api/README.md](../../workers/healthflow-api/README.md), [firestore.rules](../../firestore.rules), [api_config.dart](../../lib/services/api_config.dart), [health_coach_engine.dart](../../lib/services/health_coach_engine.dart), [AndroidManifest.xml](../../android/app/src/main/AndroidManifest.xml), [docs/cloudflare-worker-setup-guide.md](../cloudflare-worker-setup-guide.md) |
| `04-` | [health_knowledge.json](../../assets/health/health_knowledge.json), [health_rules.json](../../assets/health/health_rules.json), [health_sources.json](../../assets/health/health_sources.json), [docs/health-knowledge-source-audit.md](../health-knowledge-source-audit.md) |
| `05-` | [web/portal/README.md](../../web/portal/README.md), [web/portal/public/index.html](../../web/portal/public/index.html), [web/portal/public/health/index.html](../../web/portal/public/health/index.html), [web/portal/public/nutrition/index.html](../../web/portal/public/nutrition/index.html), [web/portal/public/download.html](../../web/portal/public/download.html), [deploy-web-portal.yml](../../.github/workflows/deploy-web-portal.yml) |
| `06-` | [docs/experiments/00-README.md](../experiments/00-README.md), [experiment-inventory.csv](../experiments/experiment-inventory.csv), [dataset_integrity_audit.py](../../tools/experiments/dataset_integrity_audit.py), [verify_report_v3.py](../../tools/report/verify_report_v3.py) |

## 2. Lịch sử commit trọng yếu (`d18f67c` → `153b23f`)

| Commit | Ngày / PR | Tóm tắt thay đổi |
|---|---|---|
| `d18f67c` | PR #41 | Mốc kiểm toán cũ (`v2.2.0+8`), nâng GitHub Actions Pages lên Node.js 24 |
| `a3f521d` | — | Thiết kế lại Trang chủ `v2.4.0`, Adaptive Goal & Smart Cadence |
| `5aa1f22` | `v3.0.0+12` | Design System Emerald Glassmorphism, Vòng tròn chỉ số tùy chỉnh, Dark Mode toàn app, Tour |
| `6b1fde7` | Batch 1–4 | UI P0, Security & Auth lifecycle, SQLite `v5` đa người dùng, Worker/AI safety & Android Release |
| `413d3e7` | PR #49 | Gỡ `build-mobile.yml` khỏi `ssiic-2026`, quét lại catalog khi release |
| `254230b` | PR #50 | Xử lý tải QR trong trình duyệt tích hợp (`download.html`) |
| `557bafb` | PR #51 | Bổ sung trang giới thiệu Sức khỏe (`web/portal/public/health/`) và gỡ `.hf-pill` trên hero |
| `153b23f` | HEAD nền | Chuyển `web/portal/public/nutrition/` thành trang trưng bày sản phẩm duyệt `1.000` món Việt |

## 3. Lệnh tái lập kiểm chứng

### 3.1. Chạy ngay trên máy host Windows (Python 3.12 stdlib)

```powershell
python tools/experiments/dataset_integrity_audit.py
python tools/experiments/dataset_integrity_audit.py --json
python web/portal/scripts/export_calisthenics_catalog.py
python -m unittest discover -s tools/report -p "test_*.py" -v
python tools/report/verify_report_v3.py
```

### 3.2. Chạy đầy đủ trên môi trường có Flutter / Node.js / Firebase Emulator

```bash
flutter analyze
flutter test
npm run check --prefix workers/healthflow-api
npm test --prefix web/portal
npm test --prefix tests/firestore-rules
```

## 4. Checklist chống tuyên bố quá mức khi thuyết trình SSIIC 2026

- [ ] **Không** công bố `accuracy` / `F1` / `FPS` cho `front_lever_form.tflite` hay `PoseAnalyzer` khi chưa có log đo thực tế.
- [ ] **Không** gọi biên sai số `±2 BPM` của unit test PPG giả lập là sai số đo camera trên người thật.
- [ ] **Không** mô tả `vn_food_lite0_v1.tflite` là công cụ ước lượng calo hay khẩu phần (mô hình chỉ gợi ý **tên món** trong `30` lớp).
- [ ] **Không** khẳng định kho tri thức sức khỏe `2.0-draft` đã qua thẩm định lâm sàng hoặc thay thế bác sĩ.
- [ ] **Không** nêu số liệu khảo sát SUS (nằm ngoài phạm vi hồ sơ này).
- [ ] Luôn nêu rõ **giới hạn runtime** khi viện dẫn `607` bài test tĩnh (chỉ khẳng định kết quả runtime khi có log chạy thật trên môi trường Flutter/Node).
