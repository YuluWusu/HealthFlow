# Bếp Xanh
Flutter MVP tiếng Việt. Cần Flutter SDK và Android Studio hoặc Xcode.

Trong thư mục này chạy:
```
flutter create --platforms=android,ios .
flutter pub get
flutter run
```
Nếu flutter create ghi đè lib/main.dart hoặc pubspec.yaml, khôi phục hai file từ ZIP trước khi chạy pub get. iOS: thêm NSCameraUsageDescription và NSPhotoLibraryUsageDescription vào ios/Runner/Info.plist với mô tả tiếng Việt. Android: image_picker sử dụng ứng dụng camera hệ thống.

Dữ liệu lưu cục bộ bằng shared_preferences. 10 công thức mẫu, giá giả định, danh sách đi chợ tính theo số lần dùng chứ chưa có định lượng. Chụp ảnh và nhập nguyên liệu thủ công, chưa có nhận diện AI. Gợi ý dựa trên quy tắc, không phải mô hình AI. Website siêu thị mở ngoài ứng dụng; không có API giá, giỏ hàng hay thanh toán tích hợp. Không có tài khoản hoặc đồng bộ đám mây. Chưa chạy build/test vì môi trường tạo mã không có Flutter SDK. Cần kiểm tra link siêu thị trước khi phát hành.
