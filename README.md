# HealthFlow v2.0 — Ứng dụng Chăm sóc Sức khỏe, Dinh dưỡng & Calisthenics 🏋️‍♂️🌾

**HealthFlow** là ứng dụng di động đa nền tảng viết bằng **Flutter**, giúp người dùng theo dõi chỉ số sức khỏe, quản lý dinh dưỡng hằng ngày và tập luyện **Calisthenics / Street-Lifting** bài bản theo lộ trình khoa học ngay trên một nền tảng thống nhất.

> **Đồ án Học phần Phát triển Ứng dụng Di động — Trường Đại học Công Thương TP.HCM (HUIT)**  

---

## 👥 Đội ngũ Phát triển & Đơn vị Quản lý

| Thành viên | Vai trò & Đóng góp chính |
| :--- | :--- |
| **Hoàng Xuân Phi Long (`YuluWusu`)** | **Nhóm trưởng Đồ án · Chủ nhiệm CLB HUIT Calisthenics** — Kiến trúc Offline-first SQLite/Firestore, Xác thực & Đồng bộ, Dashboard và Hệ sinh thái Calisthenics (Skill Tĩnh/Động 14 ngày, Street-Lifting, Công thức Calo ACSM). |
| **Huỳnh Công Tạo** | **Thành viên phát triển** — Phân hệ Tập luyện nền tảng, Nhật ký, Chuỗi Streak và Xuất báo cáo PDF/CSV. |
| **Nguyễn Đăng Khoa** | **Thành viên phát triển** — Phân hệ Sức khỏe, Đo nhịp tim qua Camera PPG, Đếm bước chân thời gian thực và AI Coach. |
| **Võ Trí Thức** | **Thành viên phát triển** — Phân hệ Dinh dưỡng, Kho dữ liệu món ăn Việt Nam, Quét mã vạch và Theo dõi Macro. |

🌐 **Trang web giới thiệu & Tri ân CLB**: [`docs/index.html`](docs/index.html) (hoạt động trực tiếp khi bật GitHub Pages).

---

## ✨ Tính năng Nổi bật

### 🏋️ Tập luyện & Hệ sinh thái Calisthenics
- **Tách biệt rõ ràng 2 phân khu `Nhóm cơ` và `Kỹ năng`** (hỗ trợ cả màn hình dọc & nằm ngang 2 cột):
  - **`Nhóm cơ` (Basic & Tạ Street-Lifting)**: Chọn mức tạ đeo thêm (`0kg` → `+30kg`) cho Kéo xà, Dip, Squat, Gập bụng, Chân và Sức bền.
  - **`Kỹ năng` (Lộ trình 14 ngày / Bậc)**:
    - **7 Cây Skill Tĩnh**: *Planche* (đến Airplane, Maltese, 1-Arm Planche), *Front Lever* (đến SAT, FL Pull-Up, FL Touch), *Back Lever*, *Handstand*, *Muscle-Up & L-Sit*, *Human Flag*, *Iron Cross & Victorian*.
    - **4 Cây Skill Động (Freestyle)**: *Swing 180 & Swing 360*, *Ollie & Bar Hops*, *Baby Giant & Giant Circle*, *Geinger & Release Moves*.
    - **Bổ trợ Skill** chuyên biệt & **Tự tạo Kéo/Đẩy & Tạ** lưu bền vững trong SQLite.
- **5 Chế độ Bấm giờ Arena**: *EMOM*, *Tabata (20s/10s)*, *AMRAP*, *Giữ tĩnh (Static Hold)* và *Tháp Reps* kèm âm thanh dẫn nhịp và tùy chọn *Tự nhập bài tập*.
- **Công thức tính Calo khoa học**: Áp dụng *2024 Compendium of Physical Activities (MET)* và phương trình chuyển hóa *ACSM*, hiệu chỉnh theo khối lượng cơ thể + tạ đeo thêm + hệ số EPOC.
- **Kho 100+ động tác ngoại tuyến** kết hợp tra cứu trực tuyến qua **WGER Open Fitness API** và **Nhắc nhở tập luyện hằng ngày**.

### ❤️ Theo dõi Sức khỏe
- Ghi nhận và theo dõi **Cân nặng, Huyết áp, Nhịp tim, Đường huyết, Giấc ngủ, Số bước chân**.
- **Đo nhịp tim bằng Camera PPG**, **Đếm bước chân nền**, tính **BMI & Điểm Sinh Lực (0–100)** tự động và **Xuất báo cáo PDF/CSV**.

### 🍎 Quản lý Dinh dưỡng
- Smart Meal Planner có 8 bước chọn bằng hình ảnh và biểu tượng, ước tính chi phí từ nguyên liệu có sẵn, chia sẻ danh sách đi chợ hoặc xuất CSV.
- Tra cứu USDA cần [cấu hình Backend Proxy](backend/README.md).
- Thư viện món ăn Việt Nam (`assets/data/vn_foods.json`), tích hợp tra cứu **Open Food Facts / USDA**, **Quét mã vạch** và **Nhận diện nhãn/món ăn bằng ML Kit**.
- Ghi nhật ký bữa ăn (Sáng, Trưa, Chiều, Phụ), tính Macro (*Calories, Protein, Carbs, Fat, Sugar, Sodium, Fiber*), theo dõi nước uống và nhắc giờ ăn/uống nước.

### 🔐 Tài khoản, Dashboard & Đồng bộ Offline-first
- Hoạt động mượt mà hoàn toàn **ngoại tuyến trên SQLite (`healthflow.db`)** ngay cả khi không cấu hình Firebase.
- Hỗ trợ tùy chọn **Firebase Authentication** (Email/Password, Google Sign-In) và **Cloud Firestore (`SyncService`)** khi cấu hình khóa cục bộ trên máy.

---

## 🏗️ Kiến trúc & Cơ sở dữ liệu

HealthFlow sử dụng kiến trúc **Offline-first Layered Architecture** (đọc/ghi SQLite tức thì trước, đồng bộ Cloud Firestore ở nền khi có phiên đăng nhập):

- `lib/data/db/tables/core_tables.dart` — `users`, `app_settings`, `sync_logs`
- `lib/data/db/tables/health_tables.dart` — `health_metrics`
- `lib/data/db/tables/workout_tables.dart` — `workouts`, `workout_logs`, `custom_workout_plans`, `workout_kv`, `workout_deletions`
- `lib/data/db/tables/nutrition_tables.dart` — `food_items`, `meal_entries`, `meal_combos`, `water_logs`

---

## 🚀 Hướng dẫn Cài đặt & Chạy trên Máy

> **Lưu ý về bảo mật:** Repository công khai đã ẩn toàn bộ khóa Firebase/Google (`google-services.json`, `firebase_options.dart`, `.env.local.json`). Khi tải từ GitHub về, ứng dụng **vẫn chạy đầy đủ mọi tính năng ở chế độ SQLite Offline** mà không cần cài đặt thêm bất kỳ khóa bí mật nào!

### 1. Yêu cầu môi trường
- **Flutter SDK** (`^3.13.2` trở lên) & **Dart SDK**
- **Android Studio / VS Code** cùng Android SDK (nếu chạy trên Android)

### 2. Các bước cài đặt & chạy nhanh (Chế độ Offline mặc định)
```bash
# 1. Tải mã nguồn về máy
git clone https://github.com/YuluWusu/HealthFlow.git
cd HealthFlow

# 2. Cài đặt thư viện
flutter pub get

# 3. Kiểm tra mã nguồn & chạy bộ kiểm thử tự động
flutter analyze
flutter test

# 4. Chạy ứng dụng trên thiết bị / máy ảo
flutter run
```

### 3. (Tùy chọn) Cấu hình AI & Firebase riêng trên máy cá nhân
Nếu muốn bật thêm AI Coach (Gemini) hoặc kết nối dự án Firebase của riêng bạn:
1. Sao chép `.env.example.json` thành `.env.local.json` và điền địa chỉ HTTPS gốc của Worker đã triển khai. Khóa USDA và Gemini chỉ đặt trên máy chủ.
   ```json
   {
     "HEALTHFLOW_API_BASE_URL": "",
     "GOOGLE_WEB_CLIENT_ID": "YOUR_GOOGLE_WEB_CLIENT_ID"
   }
   ```
2. Đặt file cấu hình Firebase của riêng bạn vào `android/app/google-services.json` (Gradle tự nhận diện nếu file tồn tại).
3. Chạy app kèm biến môi trường cục bộ:
   ```bash
   flutter run --dart-define-from-file=.env.local.json
   ```

---

## ⚠️ Lưu ý & Bản quyền
- HealthFlow là sản phẩm đồ án phục vụ mục đích học tập và hỗ trợ theo dõi sức khỏe – thể thao cá nhân, **không thay thế cho chẩn đoán hoặc tư vấn y khoa chuyên nghiệp**.
- Mã nguồn đồ án thuộc nhóm tác giả sinh viên **HUIT** và **CLB HUIT Calisthenics**.
