import '../utils/sha256.dart';

/// Tài khoản người dùng của ứng dụng HealthFlow.
///
/// [toMap] / [fromMap] được viết theo đúng dạng bản ghi của `sqflite`
/// (kiểu dữ liệu chỉ gồm int, double, String, null) nên lưu trực tiếp
/// xuống SQLite và có [toFirestoreMap] / [fromFirestoreMap] để đồng bộ lên
/// Cloud Firestore mà không gửi `password_hash`.
class User {
  final String id;
  final String fullName;
  final String email;

  /// Mật khẩu đã băm (dùng cho chế độ offline/local), không bao giờ lưu mật khẩu gốc.
  final String passwordHash;

  final double heightCm;

  /// Cân nặng hiện tại, sao chép từ chỉ số mới nhất để hiển thị nhanh.
  final double weightKg;

  final int dailyCalorieGoal;

  /// Mục tiêu sức khỏe người dùng tự mô tả, ví dụ "Giảm cân".
  final String healthGoal;

  /// Giới tính người dùng ('male' hoặc 'female').
  final String gender;

  /// Cân nặng mong muốn (kg). `null` nếu người dùng chưa đặt, dùng cho phần
  /// dự báo "bao lâu nữa đạt mục tiêu" trên màn hình Sức khỏe.
  final double? targetWeightKg;

  /// Đường dẫn tệp ảnh đại diện trên thiết bị (null nếu chưa đặt ảnh).
  final String? avatarPath;

  /// Đánh dấu tài khoản đã hoàn thành thiết lập ban đầu (onboarding) hay chưa.
  final bool onboardingDone;

  /// Nhà cung cấp đăng nhập: `'password'`, `'google'`, `'firebase'`.
  final String authProvider;

  final DateTime createdAt;

  const User({
    required this.id,
    required this.fullName,
    required this.email,
    required this.passwordHash,
    this.heightCm = 165,
    this.weightKg = 55,
    this.dailyCalorieGoal = 2000,
    this.healthGoal = 'Giữ dáng',
    this.gender = 'male',
    this.targetWeightKg,
    this.avatarPath,
    this.onboardingDone = false,
    this.authProvider = 'password',
    required this.createdAt,
  });

  /// Chỉ số khối cơ thể, tính từ chiều cao và cân nặng hiện tại.
  double get bmi {
    if (heightCm <= 0) return 0;
    final heightM = heightCm / 100;
    return weightKg / (heightM * heightM);
  }

  /// Xếp loại BMI theo chuẩn dùng trong bản thiết kế.
  String get bmiLabel {
    final value = bmi;
    if (value <= 0) return 'Chưa có dữ liệu';
    if (value < 18.5) return 'Thiếu cân';
    if (value < 25) return 'Bình thường';
    if (value < 30) return 'Thừa cân';
    return 'Béo phì';
  }

  /// Chữ cái đầu của tên, dùng làm ảnh đại diện thay thế.
  String get initial {
    final trimmed = fullName.trim();
    if (trimmed.isEmpty) return '?';
    return trimmed.substring(0, 1).toUpperCase();
  }

  User copyWith({
    String? id,
    String? fullName,
    String? email,
    String? passwordHash,
    double? heightCm,
    double? weightKg,
    int? dailyCalorieGoal,
    String? healthGoal,
    String? gender,
    double? targetWeightKg,

    // Đặt `true` để xóa cân nặng mong muốn (truyền `null` thì giữ nguyên).
    bool clearTargetWeight = false,
    String? avatarPath,
    bool? onboardingDone,
    String? authProvider,
  }) {
    return User(
      id: id ?? this.id,
      fullName: fullName ?? this.fullName,
      email: email ?? this.email,
      passwordHash: passwordHash ?? this.passwordHash,
      heightCm: heightCm ?? this.heightCm,
      weightKg: weightKg ?? this.weightKg,
      dailyCalorieGoal: dailyCalorieGoal ?? this.dailyCalorieGoal,
      healthGoal: healthGoal ?? this.healthGoal,
      gender: gender ?? this.gender,
      targetWeightKg:
          clearTargetWeight ? null : (targetWeightKg ?? this.targetWeightKg),
      avatarPath: avatarPath != null
          ? (avatarPath.isEmpty ? null : avatarPath)
          : this.avatarPath,
      onboardingDone: onboardingDone ?? this.onboardingDone,
      authProvider: authProvider ?? this.authProvider,
      createdAt: createdAt,
    );
  }

  Map<String, Object?> toMap() {
    return {
      'id': id,
      'full_name': fullName,
      'email': email,
      'password_hash': passwordHash,
      'height_cm': heightCm,
      'weight_kg': weightKg,
      'daily_calorie_goal': dailyCalorieGoal,
      'health_goal': healthGoal,
      'gender': gender,
      'target_weight_kg': targetWeightKg,
      'avatar_path': avatarPath,
      'onboarding_done': onboardingDone ? 1 : 0,
      'auth_provider': authProvider,
      'created_at': createdAt.millisecondsSinceEpoch,
    };
  }

  /// Dữ liệu gửi lên Cloud Firestore (không gửi `password_hash`).
  Map<String, Object?> toFirestoreMap() {
    return {
      'id': id,
      'full_name': fullName,
      'email': email.trim().toLowerCase(),
      'height_cm': heightCm,
      'weight_kg': weightKg,
      'daily_calorie_goal': dailyCalorieGoal,
      'health_goal': healthGoal,
      'gender': gender,
      'target_weight_kg': targetWeightKg,
      'onboarding_done': onboardingDone,
      'auth_provider': authProvider,
      'created_at': createdAt.millisecondsSinceEpoch,
      'updated_at': DateTime.now().millisecondsSinceEpoch,
    };
  }

  factory User.fromMap(Map<String, Object?> map) {
    final rawOnboarding = map['onboarding_done'];
    final onboardingDone = rawOnboarding is bool
        ? rawOnboarding
        : ((rawOnboarding as num?)?.toInt() ?? 0) == 1;

    return User(
      id: map['id'] as String,
      fullName: map['full_name'] as String,
      email: map['email'] as String,
      passwordHash: map['password_hash'] as String? ?? '',
      heightCm: (map['height_cm'] as num?)?.toDouble() ?? 165,
      weightKg: (map['weight_kg'] as num?)?.toDouble() ?? 55,
      dailyCalorieGoal: (map['daily_calorie_goal'] as num?)?.toInt() ?? 2000,
      healthGoal: map['health_goal'] as String? ?? 'Giữ dáng',
      gender: map['gender'] as String? ?? 'male',
      targetWeightKg: (map['target_weight_kg'] as num?)?.toDouble(),
      avatarPath: map['avatar_path'] as String?,
      onboardingDone: onboardingDone,
      authProvider: map['auth_provider'] as String? ?? 'password',
      createdAt: DateTime.fromMillisecondsSinceEpoch(
        (map['created_at'] as num?)?.toInt() ?? 0,
      ),
    );
  }

  factory User.fromFirestoreMap(
    Map<String, Object?> map, {
    String? idOverride,
    String existingPasswordHash = '',
    String? existingAvatarPath,
  }) {
    final rawOnboarding = map['onboarding_done'];
    final onboardingDone = rawOnboarding is bool
        ? rawOnboarding
        : ((rawOnboarding as num?)?.toInt() ?? 0) == 1;

    return User(
      id: idOverride ?? (map['id'] as String? ?? ''),
      fullName: map['full_name'] as String? ?? 'Người dùng',
      email: map['email'] as String? ?? '',
      passwordHash: existingPasswordHash,
      heightCm: (map['height_cm'] as num?)?.toDouble() ?? 165,
      weightKg: (map['weight_kg'] as num?)?.toDouble() ?? 55,
      dailyCalorieGoal: (map['daily_calorie_goal'] as num?)?.toInt() ?? 2000,
      healthGoal: map['health_goal'] as String? ?? 'Giữ dáng',
      gender: map['gender'] as String? ?? 'male',
      targetWeightKg: (map['target_weight_kg'] as num?)?.toDouble(),
      avatarPath: existingAvatarPath,
      onboardingDone: onboardingDone,
      authProvider: map['auth_provider'] as String? ?? 'firebase',
      createdAt: DateTime.fromMillisecondsSinceEpoch(
        (map['created_at'] as num?)?.toInt() ??
            DateTime.now().millisecondsSinceEpoch,
      ),
    );
  }
}

/// Băm mật khẩu bằng SHA-256 kèm "muối" theo email để hai tài khoản dùng
/// cùng mật khẩu vẫn cho ra giá trị băm khác nhau.
///
/// Lưu ý: dùng làm lớp xác thực dự phòng khi chạy offline / chưa kết nối Firebase.
String hashPassword(String rawPassword, String email) {
  final salt = email.trim().toLowerCase();
  return sha256Hex('healthflow::$salt::$rawPassword');
}
