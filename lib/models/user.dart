import '../utils/health_assessor.dart';
import '../utils/sha256.dart';

/// Mức độ vận động hằng ngày dùng để tính TDEE (Mifflin–St Jeor).
enum ActivityLevel {
  sedentary('sedentary', 'Ít vận động', 'Ngồi nhiều, ít tập thể dục', 1.2),
  light('light', 'Vận động nhẹ', 'Đi bộ, tập nhẹ 1–3 buổi/tuần', 1.375),
  moderate('moderate', 'Vận động vừa', 'Tập luyện 3–5 buổi/tuần', 1.55),
  active('active', 'Năng động', 'Tập cường độ cao 6–7 buổi/tuần', 1.725);

  const ActivityLevel(this.storeName, this.label, this.subtitle, this.multiplier);

  final String storeName;
  final String label;
  final String subtitle;
  final double multiplier;

  static ActivityLevel fromStoreName(String? value) {
    for (final level in ActivityLevel.values) {
      if (level.storeName == value) return level;
    }
    return ActivityLevel.light;
  }
}

/// Tài khoản người dùng của ứng dụng HealthFlow.
///
/// Tách bạch rõ ràng:
/// - [fullName]: Họ và tên đầy đủ (dùng trong hồ sơ cá nhân, báo cáo sức khỏe).
/// - [displayName]: Tên hiển thị / biệt danh thân thiện (dùng ở lời chào Trang chủ, Cài đặt).
/// - [birthDate]: Ngày tháng năm sinh; [age] được tự động tính chính xác theo ngày hiện tại.
class User {
  final String id;

  /// Họ và tên đầy đủ của người dùng.
  final String fullName;

  /// Tên hiển thị (nếu để trống sẽ tự lấy theo [fullName]).
  final String displayName;

  final String email;

  /// Mật khẩu đã băm (dùng cho chế độ offline/local), không bao giờ lưu mật khẩu gốc.
  final String passwordHash;

  final double heightCm;

  /// Cân nặng hiện tại, sao chép từ chỉ số mới nhất để hiển thị nhanh.
  final double weightKg;

  /// Ngày tháng năm sinh của người dùng.
  final DateTime? birthDate;

  /// Tuổi dự phòng cho dữ liệu cũ chưa có [birthDate].
  final int _fallbackAge;

  /// Mức độ vận động (`sedentary`, `light`, `moderate`, `active`).
  final String activityLevel;

  final int dailyCalorieGoal;

  /// Mục tiêu sức khỏe người dùng tự mô tả, ví dụ "Giảm cân".
  final String healthGoal;

  /// Giới tính người dùng ('male' hoặc 'female').
  final String gender;

  /// Cân nặng mong muốn (kg). `null` nếu người dùng chưa đặt.
  final double? targetWeightKg;

  /// Đường dẫn tệp ảnh đại diện trên thiết bị (null nếu chưa đặt ảnh).
  final String? avatarPath;

  /// Ảnh đại diện nén Base64 đồng bộ qua đám mây khi đăng nhập máy khác.
  final String? avatarBase64;

  /// Đánh dấu tài khoản đã hoàn thành thiết lập ban đầu (onboarding) hay chưa.
  final bool onboardingDone;

  /// Nhà cung cấp đăng nhập: `'password'`, `'google'`, `'firebase'`.
  final String authProvider;

  final DateTime createdAt;

  const User({
    required this.id,
    required this.fullName,
    String? displayName,
    required this.email,
    required this.passwordHash,
    this.heightCm = 165,
    this.weightKg = 55,
    int age = 25,
    this.birthDate,
    this.activityLevel = 'light',
    this.dailyCalorieGoal = 2000,
    this.healthGoal = 'Giữ dáng',
    this.gender = 'male',
    this.targetWeightKg,
    this.avatarPath,
    this.avatarBase64,
    this.onboardingDone = false,
    this.authProvider = 'password',
    required this.createdAt,
  })  : displayName = displayName ?? '',
        _fallbackAge = age;

  /// Tên hiển thị thực tế trên giao diện (ưu tiên [displayName], nếu trống dùng [fullName]).
  String get effectiveDisplayName {
    final trimmed = displayName.trim();
    if (trimmed.isNotEmpty) return trimmed;
    return fullName.trim();
  }

  /// Tuổi (năm), tự động tính từ [birthDate] nếu có, dùng để tính BMR/TDEE sát thực tế.
  int get age {
    final dob = birthDate;
    if (dob == null) return _fallbackAge;
    final now = DateTime.now();
    var years = now.year - dob.year;
    if (now.month < dob.month ||
        (now.month == dob.month && now.day < dob.day)) {
      years--;
    }
    return years.clamp(1, 120);
  }

  /// Chuỗi ngày sinh định dạng `dd/MM/yyyy`.
  String? get birthDateFormatted {
    final dob = birthDate;
    if (dob == null) return null;
    final d = dob.day.toString().padLeft(2, '0');
    final m = dob.month.toString().padLeft(2, '0');
    return '$d/$m/${dob.year}';
  }

  ActivityLevel get activity => ActivityLevel.fromStoreName(activityLevel);
  double get activityMultiplier => activity.multiplier;
  String get activityLevelLabel => activity.label;

  /// Chỉ số khối cơ thể, tính từ chiều cao và cân nặng hiện tại.
  double get bmi {
    if (heightCm <= 0) return 0;
    final heightM = heightCm / 100;
    return weightKg / (heightM * heightM);
  }

  /// Xếp loại BMI theo chuẩn WHO Châu Á (dùng chung 1 nguồn chuẩn với [HealthAssessor.bmi]).
  String get bmiLabel => HealthAssessor.bmi(bmi).label;

  /// Chữ cái đầu của tên hiển thị, dùng làm ảnh đại diện thay thế.
  String get initial {
    final trimmed = effectiveDisplayName;
    if (trimmed.isEmpty) return '?';
    return trimmed.substring(0, 1).toUpperCase();
  }

  User copyWith({
    String? id,
    String? fullName,
    String? displayName,
    String? email,
    String? passwordHash,
    double? heightCm,
    double? weightKg,
    int? age,
    DateTime? birthDate,
    bool clearBirthDate = false,
    String? activityLevel,
    int? dailyCalorieGoal,
    String? healthGoal,
    String? gender,
    double? targetWeightKg,

    // Đặt `true` để xóa cân nặng mong muốn (truyền `null` thì giữ nguyên).
    bool clearTargetWeight = false,
    String? avatarPath,
    String? avatarBase64,
    bool? onboardingDone,
    String? authProvider,
  }) {
    return User(
      id: id ?? this.id,
      fullName: fullName ?? this.fullName,
      displayName: displayName ?? this.displayName,
      email: email ?? this.email,
      passwordHash: passwordHash ?? this.passwordHash,
      heightCm: heightCm ?? this.heightCm,
      weightKg: weightKg ?? this.weightKg,
      age: age ?? _fallbackAge,
      birthDate: clearBirthDate ? null : (birthDate ?? this.birthDate),
      activityLevel: activityLevel ?? this.activityLevel,
      dailyCalorieGoal: dailyCalorieGoal ?? this.dailyCalorieGoal,
      healthGoal: healthGoal ?? this.healthGoal,
      gender: gender ?? this.gender,
      targetWeightKg:
          clearTargetWeight ? null : (targetWeightKg ?? this.targetWeightKg),
      avatarPath: avatarPath != null
          ? (avatarPath.isEmpty ? null : avatarPath)
          : this.avatarPath,
      avatarBase64: avatarBase64 != null
          ? (avatarBase64.isEmpty ? null : avatarBase64)
          : this.avatarBase64,
      onboardingDone: onboardingDone ?? this.onboardingDone,
      authProvider: authProvider ?? this.authProvider,
      createdAt: createdAt,
    );
  }

  Map<String, Object?> toMap() {
    return {
      'id': id,
      'full_name': fullName,
      'display_name': effectiveDisplayName,
      'email': email,
      'password_hash': passwordHash,
      'height_cm': heightCm,
      'weight_kg': weightKg,
      'age': age,
      'birth_date': birthDate?.millisecondsSinceEpoch,
      'activity_level': activityLevel,
      'daily_calorie_goal': dailyCalorieGoal,
      'health_goal': healthGoal,
      'gender': gender,
      'target_weight_kg': targetWeightKg,
      'avatar_path': avatarPath,
      'avatar_base64': avatarBase64,
      'onboarding_done': onboardingDone ? 1 : 0,
      'auth_provider': authProvider,
      'created_at': createdAt.millisecondsSinceEpoch,
    };
  }

  /// Dữ liệu gửi lên đám mây (không gửi `password_hash`).
  Map<String, Object?> toFirestoreMap() {
    return {
      'id': id,
      'full_name': fullName,
      'display_name': effectiveDisplayName,
      'email': email.trim().toLowerCase(),
      'height_cm': heightCm,
      'weight_kg': weightKg,
      'age': age,
      'birth_date': birthDate?.millisecondsSinceEpoch,
      'activity_level': activityLevel,
      'daily_calorie_goal': dailyCalorieGoal,
      'health_goal': healthGoal,
      'gender': gender,
      'target_weight_kg': targetWeightKg,
      'avatar_base64': avatarBase64,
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
    final rawBirth = (map['birth_date'] as num?)?.toInt();

    return User(
      id: map['id'] as String,
      fullName: map['full_name'] as String,
      displayName: map['display_name'] as String?,
      email: map['email'] as String,
      passwordHash: map['password_hash'] as String? ?? '',
      heightCm: (map['height_cm'] as num?)?.toDouble() ?? 165,
      weightKg: (map['weight_kg'] as num?)?.toDouble() ?? 55,
      age: (map['age'] as num?)?.toInt() ?? 25,
      birthDate: rawBirth != null
          ? DateTime.fromMillisecondsSinceEpoch(rawBirth)
          : null,
      activityLevel: map['activity_level'] as String? ?? 'light',
      dailyCalorieGoal: (map['daily_calorie_goal'] as num?)?.toInt() ?? 2000,
      healthGoal: map['health_goal'] as String? ?? 'Giữ dáng',
      gender: map['gender'] as String? ?? 'male',
      targetWeightKg: (map['target_weight_kg'] as num?)?.toDouble(),
      avatarPath: map['avatar_path'] as String?,
      avatarBase64: map['avatar_base64'] as String?,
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
    final rawBirth = (map['birth_date'] as num?)?.toInt();

    return User(
      id: idOverride ?? (map['id'] as String? ?? ''),
      fullName: map['full_name'] as String? ?? 'Người dùng',
      displayName: map['display_name'] as String?,
      email: map['email'] as String? ?? '',
      passwordHash: existingPasswordHash,
      heightCm: (map['height_cm'] as num?)?.toDouble() ?? 165,
      weightKg: (map['weight_kg'] as num?)?.toDouble() ?? 55,
      age: (map['age'] as num?)?.toInt() ?? 25,
      birthDate: rawBirth != null
          ? DateTime.fromMillisecondsSinceEpoch(rawBirth)
          : null,
      activityLevel: map['activity_level'] as String? ?? 'light',
      dailyCalorieGoal: (map['daily_calorie_goal'] as num?)?.toInt() ?? 2000,
      healthGoal: map['health_goal'] as String? ?? 'Giữ dáng',
      gender: map['gender'] as String? ?? 'male',
      targetWeightKg: (map['target_weight_kg'] as num?)?.toDouble(),
      avatarPath: existingAvatarPath,
      avatarBase64: map['avatar_base64'] as String?,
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
String hashPassword(String rawPassword, String email) {
  final salt = email.trim().toLowerCase();
  return sha256Hex('healthflow::$salt::$rawPassword');
}
