import '../models/user.dart';

/// Lớp lưu trữ tài khoản.
///
/// Hỗ trợ cả [InMemoryAccountStore] (cho kiểm thử nhanh) và
/// [SqfliteAccountStore] (lưu trữ bền vững trên SQLite `healthflow.db`).
abstract class AccountStore {
  Future<List<User>> all();

  Future<User?> findByEmail(String email);

  Future<User?> findById(String id);

  Future<void> insert(User user);

  Future<void> update(User user);

  Future<void> delete(String id);
}

/// Lớp lưu trữ trong bộ nhớ, dùng cho giai đoạn kiểm thử không cần DB.
class InMemoryAccountStore implements AccountStore {
  /// Khởi tạo kho rỗng.
  InMemoryAccountStore();

  final Map<String, User> _usersById = {};
  final Map<String, String> _idByEmail = {};

  /// Tài khoản mẫu để mở app là đăng nhập được ngay, không cần đăng ký
  /// trước. Mật khẩu: `123456`.
  static const String demoEmail = 'minhanh@gmail.com';
  static const String demoPassword = '123456';

  /// Tạo đối tượng tài khoản demo dùng chung cho cả InMemory và SQLite seed.
  static User createDemoUser() {
    return User(
      id: 'user-demo',
      fullName: 'Minh Anh',
      displayName: 'Minh Anh',
      email: demoEmail,
      passwordHash: hashPassword(demoPassword, demoEmail),
      heightCm: 165,
      weightKg: 63.8,
      targetWeightKg: 58.5,
      birthDate: DateTime(2002, 5, 18),
      activityLevel: 'moderate',
      dailyCalorieGoal: 1750,
      healthGoal: 'Giảm cân',
      gender: 'female',
      onboardingDone: true,
      authProvider: 'password',
      createdAt: DateTime(2026, 9, 5),
    );
  }

  /// Tạo sẵn một tài khoản demo khớp với bản thiết kế (Minh Anh).
  factory InMemoryAccountStore.withDemoAccount() {
    final store = InMemoryAccountStore();
    final demo = createDemoUser();
    store._usersById[demo.id] = demo;
    store._idByEmail[demo.email.toLowerCase()] = demo.id;
    return store;
  }

  @override
  Future<List<User>> all() async => _usersById.values.toList();

  @override
  Future<User?> findByEmail(String email) async {
    final id = _idByEmail[email.trim().toLowerCase()];
    if (id == null) return null;
    return _usersById[id];
  }

  @override
  Future<User?> findById(String id) async => _usersById[id];

  @override
  Future<void> insert(User user) async {
    _usersById[user.id] = user;
    _idByEmail[user.email.toLowerCase()] = user.id;
  }

  @override
  Future<void> update(User user) async {
    _usersById[user.id] = user;
    _idByEmail[user.email.toLowerCase()] = user.id;
  }

  @override
  Future<void> delete(String id) async {
    final removed = _usersById.remove(id);
    if (removed != null) {
      _idByEmail.remove(removed.email.toLowerCase());
    }
  }
}
