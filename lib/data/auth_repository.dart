import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart' as fb_auth;
import 'package:flutter/material.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/account_store.dart';
import '../data/health_store.dart';
import '../models/health_metric.dart';
import '../models/user.dart';
import '../services/firebase_bootstrap.dart';
import '../services/sync_service.dart';

/// Lỗi nghiệp vụ của phần tài khoản, kèm thông báo hiển thị thẳng cho
/// người dùng bằng tiếng Việt.
class AuthException implements Exception {
  final String message;

  const AuthException(this.message);

  @override
  String toString() => message;
}

/// Kết quả yêu cầu khôi phục mật khẩu.
class PasswordResetResult {
  const PasswordResetResult({
    required this.isCloudEmailSent,
    required this.message,
    this.canResetLocally = false,
  });

  final bool isCloudEmailSent;
  final bool canResetLocally;
  final String message;
}

/// Quản lý tài khoản: đăng ký, đăng nhập, đăng nhập Google, quên mật khẩu,
/// đổi mật khẩu, cập nhật hồ sơ, xóa tài khoản và phiên làm việc.
///
/// Tự động kết hợp **Firebase Auth + Cloud Firestore** (khi đã cấu hình
/// Firebase) cùng **SQLite (`SqfliteAccountStore`)** để luôn hoạt động cả
/// khi có mạng lẫn khi offline.
class AuthRepository extends ChangeNotifier {
  AuthRepository({
    AccountStore? accountStore,
    HealthStore? healthStore,
    SyncService? syncService,
  })  : _accounts = accountStore ?? InMemoryAccountStore.withDemoAccount(),
        _health = healthStore ?? InMemoryHealthStore(),
        _sync = syncService ?? SyncService.instance;

  final AccountStore _accounts;
  final HealthStore _health;
  final SyncService _sync;

  User? _currentUser;
  bool _isRestoring = true;
  bool _isDisposed = false;

  /// Đánh dấu người dùng mới chưa hoàn thành onboarding.
  bool _needsOnboarding = false;

  static bool _googleInitialized = false;

  User? get currentUser => _currentUser;

  bool get isLoggedIn => _currentUser != null;

  /// `true` nếu người dùng mới đăng ký và chưa hoàn thành thiết lập ban đầu.
  bool get needsOnboarding => _needsOnboarding;

  /// `true` trong lúc ứng dụng đang kiểm tra phiên đăng nhập đã lưu.
  bool get isRestoring => _isRestoring;

  /// `true` nếu phiên hiện tại đang xác thực với Firebase Auth trên đám mây.
  bool get isCloudAuthActive =>
      FirebaseBootstrap.isAvailable &&
      FirebaseBootstrap.auth?.currentUser != null;

  /// Cho phép các màn hình khác đồng bộ tài khoản đang giữ trong `AccountStore`.
  AccountStore get accountStore => _accounts;

  /// Key lưu trữ phiên trong SharedPreferences.
  static const String _keyLoggedInUserId = 'logged_in_user_id';
  static const String _keyOnboardingComplete = 'onboarding_complete';

  @override
  void dispose() {
    _isDisposed = true;
    super.dispose();
  }

  void _safeNotify({bool postFrameIfMounted = false}) {
    if (_isDisposed) return;
    if (postFrameIfMounted) {
      try {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!_isDisposed) notifyListeners();
        });
        return;
      } catch (_) {
        // Trong pure Dart unit test chưa khởi tạo WidgetsBinding -> gọi trực tiếp.
      }
    }
    notifyListeners();
  }

  /// Khôi phục phiên đăng nhập đã lưu (ưu tiên Firebase Auth nếu khả dụng,
  /// sau đó đọc lại hồ sơ từ SQLite).
  Future<void> restoreSession() async {
    try {
      final fbUser = FirebaseBootstrap.auth?.currentUser;
      if (fbUser != null) {
        var user = await _accounts.findById(fbUser.uid);
        final cloudUser = await _sync.pullUserProfile(
          fbUser.uid,
          existingPasswordHash: user?.passwordHash ?? '',
          existingAvatarPath: user?.avatarPath,
        );
        if (cloudUser != null) {
          user = cloudUser;
          await _accounts.update(user);
        } else {
          user ??= User(
            id: fbUser.uid,
            fullName: fbUser.displayName?.trim().isNotEmpty == true
                ? fbUser.displayName!.trim()
                : (fbUser.email?.split('@').first ?? 'Người dùng'),
            email: (fbUser.email ?? '').toLowerCase(),
            passwordHash: '',
            authProvider: 'firebase',
            createdAt: fbUser.metadata.creationTime ?? DateTime.now(),
          );
          await _accounts.insert(user);
        }
        _currentUser = user;
        _needsOnboarding = !(await _isOnboardingDone(user));
        _isRestoring = false;
        _safeNotify();
        return;
      }

      final prefs = await SharedPreferences.getInstance();
      final savedUserId = prefs.getString(_keyLoggedInUserId);

      if (savedUserId != null && savedUserId.isNotEmpty) {
        final user = await _accounts.findById(savedUserId);
        if (user != null) {
          _currentUser = user;
          _needsOnboarding = !(await _isOnboardingDone(user));
        }
      }
    } catch (_) {
      // Bỏ qua lỗi đọc phiên.
    }

    _isRestoring = false;
    _safeNotify();
  }

  Future<bool> _isOnboardingDone(User user) async {
    if (user.onboardingDone) return true;
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool('${_keyOnboardingComplete}_${user.id}') ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Lưu phiên đăng nhập vào SharedPreferences.
  Future<void> _saveSession(String userId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_keyLoggedInUserId, userId);
    } catch (_) {}
  }

  /// Xóa phiên đăng nhập khỏi SharedPreferences.
  Future<void> _clearSession() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_keyLoggedInUserId);
    } catch (_) {}
  }

  /// Đánh dấu đã hoàn thành onboarding và lưu xuống SQLite + Firestore.
  Future<void> completeOnboarding() async {
    _needsOnboarding = false;
    final user = _currentUser;
    if (user != null) {
      final updated = user.copyWith(onboardingDone: true);
      _currentUser = updated;
      await _accounts.update(updated);
      unawaited(_sync.pushUserProfile(updated));
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setBool('${_keyOnboardingComplete}_${user.id}', true);
      } catch (_) {}
    }
    _safeNotify();
  }

  /// Đăng ký tài khoản mới và đăng nhập luôn (đưa sang onboarding).
  Future<User> register({
    required String fullName,
    required String email,
    required String password,
    required String confirmPassword,
  }) async {
    final name = fullName.trim();
    final mail = email.trim().toLowerCase();

    if (name.isEmpty) {
      throw const AuthException('Vui lòng nhập họ và tên.');
    }
    if (name.length < 2) {
      throw const AuthException('Họ và tên quá ngắn.');
    }
    if (!isValidEmail(mail)) {
      throw const AuthException('Email không hợp lệ.');
    }
    if (password.length < 6) {
      throw const AuthException('Mật khẩu cần ít nhất 6 ký tự.');
    }
    if (password != confirmPassword) {
      throw const AuthException('Mật khẩu nhập lại không khớp.');
    }

    await _delay();

    late final User user;
    final fbAuth = FirebaseBootstrap.auth;

    if (fbAuth != null) {
      try {
        final cred = await fbAuth.createUserWithEmailAndPassword(
          email: mail,
          password: password,
        );
        await cred.user?.updateDisplayName(name);
        final uid = cred.user!.uid;
        user = User(
          id: uid,
          fullName: name,
          email: mail,
          passwordHash: hashPassword(password, mail),
          onboardingDone: false,
          authProvider: 'firebase',
          createdAt: DateTime.now(),
        );
        await _accounts.insert(user);
        unawaited(_sync.pushUserProfile(user));
      } on fb_auth.FirebaseAuthException catch (e) {
        throw AuthException(_mapFirebaseAuthError(e));
      }
    } else {
      final existing = await _accounts.findByEmail(mail);
      if (existing != null) {
        throw const AuthException('Email này đã được đăng ký.');
      }

      user = User(
        id: 'user-${DateTime.now().microsecondsSinceEpoch}',
        fullName: name,
        email: mail,
        passwordHash: hashPassword(password, mail),
        onboardingDone: false,
        authProvider: 'password',
        createdAt: DateTime.now(),
      );

      await _accounts.insert(user);
    }

    await _health.seedIfEmpty(user.id);

    _currentUser = user;
    _needsOnboarding = true;
    await _saveSession(user.id);
    _safeNotify();
    return user;
  }

  /// Đăng nhập bằng email và mật khẩu.
  Future<User> login({
    required String email,
    required String password,
    bool rememberMe = true,
  }) async {
    final mail = email.trim().toLowerCase();

    if (mail.isEmpty || password.isEmpty) {
      throw const AuthException('Vui lòng nhập email và mật khẩu.');
    }
    if (!isValidEmail(mail)) {
      throw const AuthException('Email không hợp lệ.');
    }

    await _delay();

    User? user;
    final fbAuth = FirebaseBootstrap.auth;

    if (fbAuth != null) {
      try {
        final cred = await fbAuth.signInWithEmailAndPassword(
          email: mail,
          password: password,
        );
        final fbUser = cred.user!;
        final local = await _accounts.findById(fbUser.uid) ??
            await _accounts.findByEmail(mail);
        final cloud = await _sync.pullUserProfile(
          fbUser.uid,
          existingPasswordHash: hashPassword(password, mail),
          existingAvatarPath: local?.avatarPath,
        );
        user = cloud ??
            local?.copyWith(id: fbUser.uid, authProvider: 'firebase') ??
            User(
              id: fbUser.uid,
              fullName: fbUser.displayName?.trim().isNotEmpty == true
                  ? fbUser.displayName!.trim()
                  : mail.split('@').first,
              email: mail,
              passwordHash: hashPassword(password, mail),
              onboardingDone: false,
              authProvider: 'firebase',
              createdAt: fbUser.metadata.creationTime ?? DateTime.now(),
            );
        await _accounts.insert(user);
      } on fb_auth.FirebaseAuthException catch (e) {
        // Cho phép tài khoản dùng thử đăng nhập cục bộ ngay cả khi chưa tạo trên Firebase.
        if (mail == InMemoryAccountStore.demoEmail &&
            (e.code == 'user-not-found' ||
                e.code == 'invalid-credential' ||
                e.code == 'wrong-password')) {
          final demo = await _accounts.findByEmail(mail);
          if (demo != null &&
              demo.passwordHash == hashPassword(password, mail)) {
            user = demo;
          } else {
            throw AuthException(_mapFirebaseAuthError(e));
          }
        } else {
          throw AuthException(_mapFirebaseAuthError(e));
        }
      }
    } else {
      final localUser = await _accounts.findByEmail(mail);
      if (localUser == null ||
          localUser.passwordHash != hashPassword(password, mail)) {
        throw const AuthException('Email hoặc mật khẩu không đúng.');
      }
      user = localUser;
    }

    _currentUser = user;
    _needsOnboarding = !(await _isOnboardingDone(user));

    if (rememberMe) {
      await _saveSession(user.id);
    } else {
      await _clearSession();
    }

    _safeNotify();
    return user;
  }

  /// Đăng nhập bằng Google (Firebase Auth + GoogleSignIn).
  ///
  /// Khi chưa cấu hình Firebase Console, có thể truyền [demoEmail] và [demoName]
  /// để trải nghiệm luồng Google Sign-In ở chế độ cục bộ SQLite.
  Future<User> signInWithGoogle({
    String? demoEmail,
    String? demoName,
  }) async {
    final fbAuth = FirebaseBootstrap.auth;

    if (fbAuth != null) {
      try {
        if (!_googleInitialized) {
          await GoogleSignIn.instance.initialize();
          _googleInitialized = true;
        }
        final account = await GoogleSignIn.instance.authenticate();
        final idToken = account.authentication.idToken;
        final authz = await account.authorizationClient
                .authorizationForScopes(const ['email', 'profile']) ??
            await account.authorizationClient
                .authorizeScopes(const ['email', 'profile']);

        final credential = fb_auth.GoogleAuthProvider.credential(
          accessToken: authz.accessToken,
          idToken: idToken,
        );
        final userCred = await fbAuth.signInWithCredential(credential);
        final fbUser = userCred.user!;
        final mail = (fbUser.email ?? account.email).trim().toLowerCase();

        final local = await _accounts.findById(fbUser.uid);
        final cloud = await _sync.pullUserProfile(
          fbUser.uid,
          existingAvatarPath: local?.avatarPath,
        );

        final user = cloud ??
            local ??
            User(
              id: fbUser.uid,
              fullName: fbUser.displayName?.trim().isNotEmpty == true
                  ? fbUser.displayName!.trim()
                  : (account.displayName ?? mail.split('@').first),
              email: mail,
              passwordHash: '',
              onboardingDone: false,
              authProvider: 'google',
              createdAt: DateTime.now(),
            );

        await _accounts.insert(user);
        await _health.seedIfEmpty(user.id);
        unawaited(_sync.pushUserProfile(user));

        _currentUser = user;
        _needsOnboarding = !(await _isOnboardingDone(user));
        await _saveSession(user.id);
        _safeNotify();
        return user;
      } on GoogleSignInException catch (e) {
        if (e.code == GoogleSignInExceptionCode.canceled) {
          throw const AuthException('Bạn đã hủy đăng nhập Google.');
        }
        throw AuthException(
          'Không thể đăng nhập Google (${e.description ?? e.code.name}).',
        );
      } on fb_auth.FirebaseAuthException catch (e) {
        throw AuthException(_mapFirebaseAuthError(e));
      }
    }

    // Chế độ demo cục bộ khi chưa gắn google-services.json / Firebase Console.
    if (demoEmail == null || demoEmail.trim().isEmpty) {
      throw const AuthException(
        'Đăng nhập Google thật cần cấu hình Firebase Console (google-services.json).',
      );
    }

    await _delay();
    final mail = demoEmail.trim().toLowerCase();
    var user = await _accounts.findByEmail(mail);
    if (user == null) {
      user = User(
        id: 'google-${DateTime.now().microsecondsSinceEpoch}',
        fullName: (demoName?.trim().isNotEmpty == true)
            ? demoName!.trim()
            : 'Người dùng Google',
        email: mail,
        passwordHash: '',
        onboardingDone: false,
        authProvider: 'google',
        createdAt: DateTime.now(),
      );
      await _accounts.insert(user);
      await _health.seedIfEmpty(user.id);
    }

    _currentUser = user;
    _needsOnboarding = !(await _isOnboardingDone(user));
    await _saveSession(user.id);
    _safeNotify();
    return user;
  }

  /// Quên mật khẩu:
  /// - Nếu có Firebase Auth -> gửi email đặt lại mật khẩu thật.
  /// - Nếu đang chạy SQLite cục bộ -> kiểm tra tài khoản trên máy và cho phép
  ///   đặt lại mật khẩu mới khi truyền [newOfflinePassword].
  Future<PasswordResetResult> resetPassword({
    required String email,
    String? newOfflinePassword,
  }) async {
    final mail = email.trim().toLowerCase();
    if (!isValidEmail(mail)) {
      throw const AuthException('Email không hợp lệ.');
    }

    final fbAuth = FirebaseBootstrap.auth;
    if (fbAuth != null) {
      try {
        await fbAuth.sendPasswordResetEmail(email: mail);
        return PasswordResetResult(
          isCloudEmailSent: true,
          message:
              'Đã gửi liên kết đặt lại mật khẩu tới $mail. Vui lòng kiểm tra hộp thư (kể cả thư mục Spam).',
        );
      } on fb_auth.FirebaseAuthException catch (e) {
        throw AuthException(_mapFirebaseAuthError(e));
      }
    }

    await _delay();
    final user = await _accounts.findByEmail(mail);
    if (user == null) {
      throw const AuthException('Không tìm thấy tài khoản nào đăng ký bằng email này.');
    }

    if (newOfflinePassword == null) {
      return const PasswordResetResult(
        isCloudEmailSent: false,
        canResetLocally: true,
        message:
            'Đã tìm thấy tài khoản trên thiết bị. Nhập mật khẩu mới để đặt lại (chế độ SQLite cục bộ).',
      );
    }

    if (newOfflinePassword.length < 6) {
      throw const AuthException('Mật khẩu mới cần ít nhất 6 ký tự.');
    }

    final updated = user.copyWith(
      passwordHash: hashPassword(newOfflinePassword, mail),
    );
    await _accounts.update(updated);
    return const PasswordResetResult(
      isCloudEmailSent: false,
      canResetLocally: true,
      message: 'Đã đặt lại mật khẩu thành công. Bạn có thể đăng nhập bằng mật khẩu mới.',
    );
  }

  Future<void> logout() async {
    await _clearSession();
    try {
      await FirebaseBootstrap.auth?.signOut();
      if (_googleInitialized) {
        await GoogleSignIn.instance.signOut();
      }
    } catch (_) {}

    _currentUser = null;
    _needsOnboarding = false;
    _safeNotify();
  }

  /// Đổi mật khẩu của tài khoản đang đăng nhập.
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
    required String confirmPassword,
  }) async {
    final user = _currentUser;
    if (user == null) {
      throw const AuthException('Bạn cần đăng nhập để đổi mật khẩu.');
    }
    if (user.authProvider == 'google' && isCloudAuthActive) {
      throw const AuthException(
        'Tài khoản đăng nhập qua Google được quản lý bảo mật trực tiếp bởi Google.',
      );
    }
    if (user.passwordHash.isNotEmpty &&
        user.passwordHash != hashPassword(currentPassword, user.email)) {
      throw const AuthException('Mật khẩu hiện tại không đúng.');
    }
    if (newPassword.length < 6) {
      throw const AuthException('Mật khẩu mới cần ít nhất 6 ký tự.');
    }
    if (newPassword != confirmPassword) {
      throw const AuthException('Mật khẩu nhập lại không khớp.');
    }
    if (newPassword == currentPassword) {
      throw const AuthException('Mật khẩu mới trùng với mật khẩu hiện tại.');
    }

    await _delay();

    final fbUser = FirebaseBootstrap.auth?.currentUser;
    if (fbUser != null && fbUser.email != null) {
      try {
        final cred = fb_auth.EmailAuthProvider.credential(
          email: fbUser.email!,
          password: currentPassword,
        );
        await fbUser.reauthenticateWithCredential(cred);
        await fbUser.updatePassword(newPassword);
      } on fb_auth.FirebaseAuthException catch (e) {
        throw AuthException(_mapFirebaseAuthError(e));
      }
    }

    final updated = user.copyWith(
      passwordHash: hashPassword(newPassword, user.email),
    );
    await _accounts.update(updated);
    _currentUser = updated;
    _safeNotify();
  }

  /// Xóa tài khoản hiện tại khỏi SQLite và Firebase (nếu đang đăng nhập đám mây).
  Future<void> deleteCurrentAccount({String? confirmPassword}) async {
    final user = _currentUser;
    if (user == null) {
      throw const AuthException('Bạn cần đăng nhập để xóa tài khoản.');
    }
    if (user.passwordHash.isNotEmpty &&
        confirmPassword != null &&
        user.passwordHash != hashPassword(confirmPassword, user.email)) {
      throw const AuthException('Mật khẩu xác nhận không đúng.');
    }

    final fbUser = FirebaseBootstrap.auth?.currentUser;
    if (fbUser != null) {
      try {
        if (confirmPassword != null &&
            fbUser.email != null &&
            user.authProvider != 'google') {
          await fbUser.reauthenticateWithCredential(
            fb_auth.EmailAuthProvider.credential(
              email: fbUser.email!,
              password: confirmPassword,
            ),
          );
        }
        await FirebaseBootstrap.firestore
            ?.collection('users')
            .doc(fbUser.uid)
            .delete();
        await fbUser.delete();
      } on fb_auth.FirebaseAuthException catch (e) {
        throw AuthException(_mapFirebaseAuthError(e));
      }
    }

    await _accounts.delete(user.id);
    await _clearSession();
    _currentUser = null;
    _needsOnboarding = false;
    _safeNotify();
  }

  /// Cập nhật thông tin cá nhân và chỉ số cơ thể.
  Future<HealthMetric?> updateProfile({
    String? fullName,
    String? healthGoal,
    double? heightCm,
    double? weightKg,
    int? dailyCalorieGoal,
    String? gender,
    double? targetWeightKg,
    bool clearTargetWeight = false,
    String? avatarPath,
  }) async {
    final user = _currentUser;
    if (user == null) {
      throw const AuthException('Bạn cần đăng nhập để cập nhật thông tin.');
    }

    final name = fullName?.trim();
    if (name != null && name.isEmpty) {
      throw const AuthException('Họ và tên không được để trống.');
    }

    final updated = user.copyWith(
      fullName: name,
      healthGoal: healthGoal,
      heightCm: heightCm,
      weightKg: weightKg,
      dailyCalorieGoal: dailyCalorieGoal,
      gender: gender,
      targetWeightKg: targetWeightKg,
      clearTargetWeight: clearTargetWeight,
      avatarPath: avatarPath,
    );
    await _accounts.update(updated);
    _currentUser = updated;
    unawaited(_sync.pushUserProfile(updated));

    HealthMetric? newWeightMetric;
    if (weightKg != null && weightKg != user.weightKg) {
      newWeightMetric = HealthMetric(
        id: 'metric-weight-${DateTime.now().microsecondsSinceEpoch}',
        userId: updated.id,
        type: HealthMetricType.weight,
        value: weightKg,
        recordedAt: DateTime.now(),
        note: 'Cập nhật từ hồ sơ cá nhân',
      );
      await _health.insert(newWeightMetric);
    }

    _safeNotify(postFrameIfMounted: true);
    return newWeightMetric;
  }

  static String _mapFirebaseAuthError(fb_auth.FirebaseAuthException e) {
    switch (e.code) {
      case 'email-already-in-use':
        return 'Email này đã được đăng ký.';
      case 'invalid-email':
        return 'Email không hợp lệ.';
      case 'weak-password':
        return 'Mật khẩu quá yếu, cần ít nhất 6 ký tự.';
      case 'user-not-found':
      case 'wrong-password':
      case 'invalid-credential':
        return 'Email hoặc mật khẩu không đúng.';
      case 'user-disabled':
        return 'Tài khoản này đã bị vô hiệu hóa.';
      case 'too-many-requests':
        return 'Thử lại quá nhiều lần. Vui lòng đợi ít phút.';
      case 'network-request-failed':
        return 'Không có kết nối mạng. Vui lòng kiểm tra Internet.';
      case 'requires-recent-login':
        return 'Vui lòng đăng nhập lại trước khi thực hiện thao tác bảo mật này.';
      default:
        return e.message ?? 'Lỗi xác thực Firebase (${e.code}).';
    }
  }

  /// Kiểm tra định dạng email ở mức cơ bản.
  static bool isValidEmail(String email) {
    final pattern = RegExp(r'^[\w.+-]+@[\w-]+\.[\w.-]{2,}$');
    return pattern.hasMatch(email.trim());
  }

  /// Độ trễ giả lập cho thao tác cục bộ. Đặt bằng 0 khi chạy kiểm thử.
  static Duration simulatedLatency = const Duration(milliseconds: 450);

  Future<void> _delay() {
    if (simulatedLatency == Duration.zero) return Future.value();
    return Future.delayed(simulatedLatency);
  }
}
