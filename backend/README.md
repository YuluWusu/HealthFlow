# Backend Proxy của HealthFlow

Ứng dụng dùng chung một địa chỉ gốc `HEALTHFLOW_API_BASE_URL`. Chỉ điền địa chỉ gốc, không thêm đường dẫn API, tham số truy vấn hay khóa.

| Phương thức | Đường dẫn | Quyền truy cập |
| --- | --- | --- |
| GET | `/health` | Công khai |
| GET | `/api/v1/usda/foods/search?query=rice&pageSize=5` | Công khai, 1–60 kết quả |
| POST | `/api/v1/gemini/generate` | Cần Firebase ID token |

## Chạy thử trên Windows và Android Emulator

Từ thư mục HealthFlow, dùng Node.js 24 trở lên và chạy:

```cmd
node backend/usda.mjs
```

Lệnh này chạy [Worker của dự án](../workers/healthflow-api/src/index.ts) trên máy qua Node.js, cổng mặc định 8788. Có thể kiểm tra [trạng thái](http://127.0.0.1:8788/health) và [tra cứu USDA](http://127.0.0.1:8788/api/v1/usda/foods/search?query=rice&pageSize=5). Nếu cổng đang được dùng, kiểm tra trạng thái trước khi mở thêm tiến trình.

Mở cửa sổ khác và chạy `flutter run`. Khi chưa đặt URL, bản debug dùng `http://127.0.0.1:8788` cho USDA trên máy tính và `http://10.0.2.2:8788` trên Android Emulator. Trên điện thoại thật, dùng địa chỉ HTTPS đã triển khai. Bản release chỉ nhận HTTPS và tắt tra cứu USDA khi thiếu cấu hình. Món Việt vẫn hoạt động ngoại tuyến.

Máy chủ cục bộ dùng chế độ demo USDA có giới hạn nếu chưa đặt khóa riêng. Có thể cấu hình `USDA_API_KEY` trong `backend/.env` rồi khởi động lại. Muốn thử Gemini, đặt thêm `GEMINI_API_KEY` và `FIREBASE_PROJECT_ID` trên máy chủ, đăng nhập Firebase và chỉ định địa chỉ Worker rõ ràng khi chạy Flutter. Nếu chưa cấu hình, trợ lý dùng dữ liệu trên thiết bị.

## Kết nối Cloudflare

Xem [mã nguồn và hướng dẫn Worker](../workers/healthflow-api/README.md). Cấu hình khóa nhà cung cấp tại Cloudflare, thu hồi khóa cũ từng xuất hiện trong Git. Sao chép `.env.example.json` thành `.env.local.json`, điền URL HTTPS thực của Worker vào `HEALTHFLOW_API_BASE_URL` và chạy:

```cmd
flutter run --dart-define-from-file=.env.local.json
```

Dùng cùng tham số khi build APK. Không đặt khóa USDA hoặc Gemini vào Flutter. Nếu URL trống trong bản release, ứng dụng không gọi máy chủ mặc định.

## Kiểm thử

```cmd
node --test backend/usda.test.mjs workers/healthflow-api/test/worker.test.ts
flutter test test/usda_food_service_test.dart test/remote_coach_service_test.dart
flutter test --dart-define=RUN_WORKER_TEST=true test/worker_integration_test.dart
```

Khi proxy cục bộ đang chạy, lệnh sau tra cứu thật một món qua dịch vụ Flutter:

```cmd
flutter test --dart-define=RUN_USDA_LIVE_TEST=true --dart-define=HEALTHFLOW_API_BASE_URL=http://127.0.0.1:8788 test/usda_food_service_test.dart
```
