# Bếp Xanh
Flutter MVP tiếng Việt. Cần Flutter SDK và Android Studio hoặc Xcode.

Trong thư mục này chạy:
```
flutter pub get
flutter analyze
flutter test
flutter run
```

Android dùng khóa phát hành trong `android/key.properties` với các trường `storeFile`, `storePassword`, `keyAlias` và `keyPassword`. Nếu thiếu tệp này, bản release chưa được ký.

Dữ liệu lưu cục bộ bằng shared_preferences. 10 công thức mẫu, giá giả định, danh sách đi chợ tính theo số lần dùng chứ chưa có định lượng. Chụp ảnh và nhập nguyên liệu thủ công, chưa có nhận diện AI. Gợi ý dựa trên quy tắc, không phải mô hình AI. Website siêu thị mở ngoài ứng dụng; không có API giá, giỏ hàng hay thanh toán tích hợp. Không có tài khoản hoặc đồng bộ đám mây. Cần kiểm tra link siêu thị trước khi phát hành.
