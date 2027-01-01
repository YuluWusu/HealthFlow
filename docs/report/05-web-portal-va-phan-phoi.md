# 05 — Web Portal và Phân phối Ứng dụng

## 1. Kiến trúc tổng thể Web Portal (`web/portal/`)

Web Portal là trang web tĩnh xây dựng bằng **HTML5 + CSS3 + Vanilla JS + Bootstrap 5.3** (không đụng tới `docs/index.html` và `web/index.html`), sử dụng bộ màu **Emerald** đồng nhất với ứng dụng mobile và triển khai tự động trên GitHub Pages tại `https://yuluwusu.github.io/HealthFlow/`.

```mermaid
flowchart LR
  CODE["Dart Sources + Flutter Assets"] --> PY["export_calisthenics_catalog.py"]
  CODE --> NODE["export-nutrition.mjs (Node 22)"]
  PY --> PUB["web/portal/public/"]
  NODE --> PUB
  REL["GitHub Release (v* tag)"] --> CFG["generate_release_config.py + generate_qr.py"]
  CFG --> PUB
  PUB --> PAGES["GitHub Pages (actions/deploy-pages@v5)"]
```

## 2. Bốn phân khu của Web Portal tại `153b23f`

| Phân khu | Đường dẫn | Nội dung & tính năng nổi bật | Nguồn / Commit |
|---|---|---|---|
| **Trang chủ (Landing)** | [web/portal/public/index.html](../../web/portal/public/index.html) | Giới thiệu 3 trụ cột, duyệt **`178` bài tập** Calisthenics, **`16` cây kỹ năng** (`12` tĩnh + `4` động, `95` bậc), **`17` giáo án** (`6` cơ bản + `11` bổ trợ), `92` ảnh UI; hiển thị mã QR tải ứng dụng và checksum SHA-256 | `export_calisthenics_catalog.py`, PR #38, PR #51 (`557bafb`) |
| **Giới thiệu Sức khỏe** | [web/portal/public/health/index.html](../../web/portal/public/health/index.html) | Trình bày quy trình từ ghi nhận đến phân tích 7 chỉ số, cách tính toán, trợ lý sức khỏe và **12 kịch bản kiểm thử tín hiệu PPG** | PR #51 (`557bafb`) |
| **Giới thiệu Dinh dưỡng Việt** | [web/portal/public/nutrition/index.html](../../web/portal/public/nutrition/index.html) | Trang trưng bày sản phẩm cho phép tìm kiếm/lọc **`1.000` món Việt**, xem **`63` công thức**, **`57` nguyên liệu**, công nghệ `EfficientNet-Lite0` **`30` lớp món**, Smart Meal Planner & tra cứu USDA/Open Food Facts; kèm **`7` unit test** ([nutrition.test.mjs](../../web/portal/tests/nutrition.test.mjs)) | `153b23f` |
| **Tải thông minh qua QR** | [web/portal/public/download.html](../../web/portal/public/download.html) | Tự nhận diện Android (`.apk`) / iOS (`.ipa` unsigned) từ `config.js` để kích hoạt tải trực tiếp; xử lý phòng lỗi cho trình duyệt tích hợp | PR #50 (`254230b`) |

## 3. Xử lý lỗi tải QR trên trình duyệt tích hợp (PR #50 — `254230b`)

Khi quét mã QR bằng **Zalo** (hoặc các ứng dụng mạng xã hội phổ biến), WebView tích hợp không hỗ trợ tải trực tiếp tệp cài đặt `.apk`/`.ipa` từ GitHub Releases (`Content-Disposition: attachment`), dẫn đến lỗi **"Định dạng không được hỗ trợ"**.

Giải pháp đã triển khai trong [download.html](../../web/portal/public/download.html):

1. **Nhận diện trình duyệt tích hợp:** `Zalo`, `Facebook`/`Messenger`, `Instagram`, `TikTok`, `WeChat`, `LINE` và Android WebView (`; wv)`).
2. **Không tự redirect trong WebView:** thay bằng giao diện hướng dẫn ngắn 2 bước mở bằng Chrome/Safari, nút **Sao chép link** (có fallback `execCommand` và ô input thủ công nếu Clipboard API bị chặn).
3. **Hỗ trợ `intent://` an toàn trên Android:** nút **Mở trình duyệt ngoài** chỉ gắn khi `shareUrl` là `https://`, có `S.browser_fallback_url`, và **chỉ chạy khi người dùng bấm** (không auto-fire lúc mở trang).
4. **Giữ lối thoát dự phòng:** gom nút tải trực tiếp `.apk`/`.ipa` vào mục thu gọn **Tải trực tiếp** để tránh bấm nhầm trong Zalo nhưng không khóa người dùng nếu UA trùng giả.
5. **Giữ nguyên luồng chuẩn:** trên Chrome Android / Safari iOS thông thường, trang vẫn tự động chuyển hướng tải đúng tệp theo thiết bị.

## 4. Quy trình CI/CD GitHub Pages & phân phối bản cài

Workflow [.github/workflows/deploy-web-portal.yml](../../.github/workflows/deploy-web-portal.yml) tự chạy khi `push` vào `ssiic-2026`, khi có sự kiện `release` (`published`, `edited`, `deleted`), hoặc `workflow_dispatch`:

1. Quét lại danh mục Calisthenics (`export_calisthenics_catalog.py`) và build + test module Dinh dưỡng (`npm ci --ignore-scripts`, `npm run build`, `npm test` trên Node.js 22).
2. Validate 4 tệp JSON trong `web/portal/public/data/`.
3. Sinh `portal-qr.svg` trỏ tới `<portal-url>/download.html` (`generate_qr.py`) và sinh `config.js` từ Release mới nhất (`generate_release_config.py`: version, URL `.apk`/`.ipa`, SHA-256).
4. Đóng gói và triển khai qua `actions/upload-pages-artifact@v5` và `actions/deploy-pages@v5`.

### 4.1. Thay đổi quy trình build mobile & lưu ý vận hành

- Từ **PR #49 (`413d3e7`)**, `.github/workflows/build-mobile.yml` đã bị **xóa khỏi `ssiic-2026`** để chủ động build release local và không tốn phút runner macOS/Linux.
- **Lưu ý vận hành đã ghi nhận:** trên GitHub, cần admin repo kiểm tra 2 điểm: (a) môi trường `github-pages` hiện chỉ cho phép nhánh `main`/`ssiic-2026` nên sự kiện `release` theo tag `v*` bị chặn bởi environment protection rule nếu chưa thêm tag rule `v*`; (b) file `build-mobile.yml` vẫn còn nằm trên nhánh mặc định `main` nếu chưa dọn đồng bộ. Chi tiết hướng dẫn sử dụng portal xem tại [web/portal/README.md](../../web/portal/README.md).
