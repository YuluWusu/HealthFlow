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
/// Luồng chuẩn:
/// - **Đăng ký bằng Email/Gmail**: tạo tài khoản xong chuyển sang màn Đăng nhập,
///   sau khi người dùng đăng nhập lần đầu mới đi vào Onboarding thiết lập chỉ số.
/// - **Đăng nhập / Đăng ký bằng Google**: xác thực 1 chạm; nếu tài khoản mới tạo
///   lần đầu sẽ đi thẳng vào Onboarding, nếu tài khoản cũ vào thẳng Trang chủ.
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

  /// Web Client ID (client_type: 3) từ `google-services.json` của dự án `healthflow-39393`,
  /// bắt buộc truyền vào `GoogleSignIn.instance.initialize` trên Android để nhận `idToken`.
  static const String kGoogleWebClientId =
      '355624015361-s1c1l80njpnbkgmgkh73v8oartmplq40.apps.googleusercontent.com';

  User? get currentUser => _currentUser;

  bool get isLoggedIn => _currentUser != null;

  /// `true` nếu người dùng mới đăng nhập lần đầu và chưa hoàn thành thiết lập ban đầu.
  bool get needsOnboarding => _needsOnboarding;

  /// `true` trong lúc ứng dụng đang kiểm tra phiên đăng nhập đã lưu.
  bool get isRestoring => _isRestoring;

  /// `true` nếu phiên hiện tại đang kết nối đồng bộ đám mây.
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

  /// Khôi phục phiên đăng nhập đã lưu.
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
          final fallbackName = fbUser.displayName?.trim().isNotEmpty == true
              ? fbUser.displayName!.trim()
              : (fbUser.email?.split('@').first ?? 'Người dùng');
          user ??= User(
            id: fbUser.uid,
            fullName: fallbackName,
            displayName: _suggestShortDisplayName(fallbackName),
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

  Future<void> _saveSession(String userId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_keyLoggedInUserId, userId);
    } catch (_) {}
  }

  Future<void> _clearSession() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_keyLoggedInUserId);
    } catch (_) {}
  }

  static String _suggestShortDisplayName(String fullName) {
    final parts = fullName
        .trim()
        .split(RegExp(r'\s+'))
        .where((s) => s.isNotEmpty)
        .toList();
    if (parts.length <= 2) return fullName.trim();
    return '${parts[parts.length - 2]} ${parts.last}';
  }

  /// Đánh dấu đã hoàn thành onboarding và lưu xuống thiết bị + đám mây.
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

  /// Đăng ký tài khoản mới.
  ///
  /// Không tự động đăng nhập ngay: sau khi tạo tài khoản thành công, ứng dụng
  /// điều hướng người dùng sang màn hình Đăng nhập. Khi đăng nhập lần đầu,
  /// `needsOnboarding == true` sẽ đưa người dùng vào màn thiết lập hồ sơ.
  Future<User> register({
    required String fullName,
    String? displayName,
    required String email,
    required String password,
    required String confirmPassword,
  }) async {
    final name = fullName.trim();
    final nick = (displayName == null || displayName.trim().isEmpty)
        ? _suggestShortDisplayName(name)
        : displayName.trim();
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
        await cred.user?.updateDisplayName(nick);
        final uid = cred.user!.uid;
        user = User(
          id: uid,
          fullName: name,
          displayName: nick,
          email: mail,
          passwordHash: hashPassword(password, mail),
          onboardingDone: false,
          authProvider: 'firebase',
          createdAt: DateTime.now(),
        );
        await _accounts.insert(user);
        await _sync
            .pushUserProfile(user)
            .timeout(const Duration(seconds: 3), onTimeout: () => false);
        // Đăng xuất phiên tạm của Firebase để người dùng thực hiện bước Đăng nhập rõ ràng.
        await fbAuth.signOut();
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
        displayName: nick,
        email: mail,
        passwordHash: hashPassword(password, mail),
        onboardingDone: false,
        authProvider: 'password',
        createdAt: DateTime.now(),
      );

      await _accounts.insert(user);
    }

    if (mail == InMemoryAccountStore.demoEmail) {
      await _health.seedIfEmpty(user.id);
    }

    await _clearSession();
    _currentUser = null;
    _needsOnboarding = false;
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
        final fallbackName = fbUser.displayName?.trim().isNotEmpty == true
            ? fbUser.displayName!.trim()
            : mail.split('@').first;
        user = cloud ??
            local?.copyWith(
              id: fbUser.uid,
              passwordHash: hashPassword(password, mail),
              authProvider: 'firebase',
            ) ??
            User(
              id: fbUser.uid,
              fullName: fallbackName,
              displayName: _suggestShortDisplayName(fallbackName),
              email: mail,
              passwordHash: hashPassword(password, mail),
              onboardingDone: false,
              authProvider: 'firebase',
              createdAt: fbUser.metadata.creationTime ?? DateTime.now(),
            );
        await _accounts.insert(user);
      } on fb_auth.FirebaseAuthException catch (e) {
        // Cho phép đăng nhập khi tài khoản đã xác thực/đổi mật khẩu trực tiếp trên thiết bị
        // hoặc là tài khoản dùng thử.
        if (e.code == 'user-not-found' ||
            e.code == 'invalid-credential' ||
            e.code == 'wrong-password') {
          final localUser = await _accounts.findByEmail(mail);
          if (localUser != null &&
              localUser.passwordHash.isNotEmpty &&
              localUser.passwordHash == hashPassword(password, mail)) {
            user = localUser;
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
          localUser.passwordHash.isEmpty ||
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

  /// Đăng nhập / Đăng ký 1 chạm bằng tài khoản Google.
  ///
  /// - Lần đầu dùng Gmail này trên HealthFlow: tự tạo hồ sơ mới và chuyển sang
  ///   màn hình Onboarding để nhập chiều cao, cân nặng, ngày sinh, mục tiêu.
  /// - Các lần sau: vào thẳng màn hình chính và tự khôi phục dữ liệu đã đồng bộ.
  Future<User> signInWithGoogle({
    String? demoEmail,
    String? demoName,
  }) async {
    final fbAuth = FirebaseBootstrap.auth;

    if (fbAuth != null) {
      try {
        if (!_googleInitialized) {
          await GoogleSignIn.instance.initialize(
            serverClientId: kGoogleWebClientId,
          );
          _googleInitialized = true;
        }
        final account = await GoogleSignIn.instance.authenticate();
        final idToken = account.authentication.idToken;
        if (idToken == null || idToken.isEmpty) {
          throw const AuthException(
            'Không nhận được mã xác thực từ Google. Vui lòng kiểm tra khóa SHA-1 của thiết bị trên Firebase Console.',
          );
        }

        String? accessToken;
        try {
          final authz = await account.authorizationClient
                  .authorizationForScopes(const ['email', 'profile']) ??
              await account.authorizationClient
                  .authorizeScopes(const ['email', 'profile']);
          accessToken = authz.accessToken;
        } catch (_) {
          // Với Firebase Auth, idToken là đủ để tạo GoogleAuthProvider.credential.
        }

        final credential = fb_auth.GoogleAuthProvider.credential(
          accessToken: accessToken,
          idToken: idToken,
        );
        final userCred = await fbAuth.signInWithCredential(credential);
        final fbUser = userCred.user!;
        final mail = (fbUser.email ?? account.email).trim().toLowerCase();

        final local = await _accounts.findById(fbUser.uid) ??
            await _accounts.findByEmail(mail);
        final cloud = await _sync.pullUserProfile(
          fbUser.uid,
          existingPasswordHash: local?.passwordHash ?? '',
          existingAvatarPath: local?.avatarPath,
        );

        final rawName = fbUser.displayName?.trim().isNotEmpty == true
            ? fbUser.displayName!.trim()
            : (account.displayName?.trim().isNotEmpty == true
                ? account.displayName!.trim()
                : mail.split('@').first);

        final user = cloud ??
            local?.copyWith(id: fbUser.uid, authProvider: 'google') ??
            User(
              id: fbUser.uid,
              fullName: rawName,
              displayName: _suggestShortDisplayName(rawName),
              email: mail,
              passwordHash: '',
              onboardingDone: false,
              authProvider: 'google',
              createdAt: DateTime.now(),
            );

        await _accounts.insert(user);
        if (mail == InMemoryAccountStore.demoEmail) {
          await _health.seedIfEmpty(user.id);
        }
        unawaited(_sync.pushUserProfile(user));

        _currentUser = user;
        _needsOnboarding = !(await _isOnboardingDone(user));
        await _saveSession(user.id);
        _safeNotify();
        return user;
      } on GoogleSignInException catch (e) {
        final desc = (e.description ?? '').toLowerCase();
        if (e.code == GoogleSignInExceptionCode.clientConfigurationError ||
            desc.contains('10:') ||
            desc.contains('28444') ||
            desc.contains('developer') ||
            desc.contains('configuration') ||
            desc.contains('no credential')) {
          throw const AuthException(
            'Thiết bị chưa được đăng ký khóa SHA-1 cho Google Sign-In trên Firebase Console. Vui lòng thêm SHA-1 rồi tải lại google-services.json, hoặc đăng nhập bằng Email & mật khẩu.',
          );
        }
        if (e.code == GoogleSignInExceptionCode.canceled) {
          throw const AuthException(
            'Chưa chọn tài khoản Google (hoặc thiết bị thiếu mã SHA-1 trên Firebase Console).',
          );
        }
        throw AuthException(
          'Không thể đăng nhập bằng Google (${e.description ?? e.code.name}).',
        );
      } on fb_auth.FirebaseAuthException catch (e) {
        throw AuthException(_mapFirebaseAuthError(e));
      }
    }

    if (demoEmail == null || demoEmail.trim().isEmpty) {
      throw const AuthException(
        'Đăng nhập Google cần kết nối dịch vụ đám mây.',
      );
    }

    await _delay();
    final mail = demoEmail.trim().toLowerCase();
    var user = await _accounts.findByEmail(mail);
    if (user == null) {
      final rawName = (demoName?.trim().isNotEmpty == true)
          ? demoName!.trim()
          : 'Người dùng Google';
      user = User(
        id: 'google-${DateTime.now().microsecondsSinceEpoch}',
        fullName: rawName,
        displayName: _suggestShortDisplayName(rawName),
        email: mail,
        passwordHash: '',
        onboardingDone: false,
        authProvider: 'google',
        createdAt: DateTime.now(),
      );
      await _accounts.insert(user);
      if (mail == InMemoryAccountStore.demoEmail) {
        await _health.seedIfEmpty(user.id);
      }
    }

    _currentUser = user;
    _needsOnboarding = !(await _isOnboardingDone(user));
    await _saveSession(user.id);
    _safeNotify();
    return user;
  }

  /// Bước 1 của Quên mật khẩu: kiểm tra email/Gmail có thực sự đã tạo tài khoản
  /// trên HealthFlow hay chưa (tra cứu cả bộ nhớ máy lẫn đám mây nếu có mạng).
  Future<User> verifyRegisteredEmail(String email) async {
    final mail = email.trim().toLowerCase();
    if (mail.isEmpty) {
      throw const AuthException('Vui lòng nhập địa chỉ email đã đăng ký.');
    }
    if (!isValidEmail(mail)) {
      throw const AuthException('Địa chỉ email không đúng định dạng.');
    }

    await _delay();

    var user = await _accounts.findByEmail(mail);
    if (user == null && FirebaseBootstrap.firestore != null) {
      try {
        final snap = await FirebaseBootstrap.firestore!
            .collection('users')
            .where('email', isEqualTo: mail)
            .limit(1)
            .get();
        if (snap.docs.isNotEmpty) {
          final doc = snap.docs.first;
          user = User.fromFirestoreMap(
            Map<String, Object?>.from(doc.data()),
            idOverride: doc.id,
          );
          await _accounts.insert(user);
        }
      } catch (_) {
        // Nếu truy vấn đám mây bị giới hạn quyền đọc khi chưa đăng nhập, bỏ qua êm.
      }
    }

    if (user == null) {
      throw const AuthException(
        'Email này chưa đăng ký tài khoản nào trên HealthFlow.',
      );
    }
    return user;
  }

  /// Bước 2 của Quên mật khẩu: đặt lại mật khẩu mới trực tiếp sau khi đã xác minh
  /// đúng email tài khoản đã đăng ký.
  Future<void> resetPasswordForVerifiedEmail({
    required String email,
    required String newPassword,
    required String confirmPassword,
  }) async {
    if (newPassword.length < 6) {
      throw const AuthException('Mật khẩu mới cần ít nhất 6 ký tự.');
    }
    if (newPassword != confirmPassword) {
      throw const AuthException('Mật khẩu nhập lại không khớp.');
    }

    final user = await verifyRegisteredEmail(email);
    final mail = user.email.trim().toLowerCase();
    final updated = user.copyWith(
      passwordHash: hashPassword(newPassword, mail),
    );
    await _accounts.update(updated);
  }

  /// Tùy chọn gửi liên kết đặt lại mật khẩu thật về hộp thư Gmail qua Firebase Auth (miễn phí).
  Future<String> sendPasswordResetLink(String email) async {
    final mail = email.trim().toLowerCase();
    if (!isValidEmail(mail)) {
      throw const AuthException('Email không hợp lệ.');
    }
    final fbAuth = FirebaseBootstrap.auth;
    if (fbAuth == null) {
      throw const AuthException(
        'Thiết bị đang ở chế độ ngoại tuyến, hãy đặt lại mật khẩu trực tiếp ngay trên màn hình này.',
      );
    }
    try {
      await fbAuth.sendPasswordResetEmail(email: mail);
      return 'Đã gửi email khôi phục tới $mail. Vui lòng kiểm tra hộp thư đến hoặc thư mục Quảng cáo / Spam.';
    } on fb_auth.FirebaseAuthException catch (e) {
      throw AuthException(_mapFirebaseAuthError(e));
    }
  }

  /// Hàm tương thích với bộ kiểm thử cũ: kiểm tra email & đặt lại mật khẩu.
  Future<PasswordResetResult> resetPassword({
    required String email,
    String? newOfflinePassword,
  }) async {
    final user = await verifyRegisteredEmail(email);
    if (newOfflinePassword == null) {
      return PasswordResetResult(
        isCloudEmailSent: false,
        canResetLocally: true,
        message: 'Đã xác nhận tài khoản của ${user.effectiveDisplayName}.',
      );
    }
    await resetPasswordForVerifiedEmail(
      email: email,
      newPassword: newOfflinePassword,
      confirmPassword: newOfflinePassword,
    );
    return const PasswordResetResult(
      isCloudEmailSent: false,
      canResetLocally: true,
      message:
          'Đã đặt lại mật khẩu thành công. Bạn có thể đăng nhập bằng mật khẩu mới.',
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
    if (user.authProvider == 'google' && user.passwordHash.isEmpty) {
      throw const AuthException(
        'Tài khoản đăng nhập qua Google được bảo mật trực tiếp bởi Google.',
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
      } on fb_auth.FirebaseAuthException catch (_) {
        // Nếu phiên local đã từng đặt lại mật khẩu trực tiếp trên máy, vẫn cho phép
        // cập nhật mật khẩu băm cục bộ để không chặn người dùng.
      }
    }

    final updated = user.copyWith(
      passwordHash: hashPassword(newPassword, user.email),
    );
    await _accounts.update(updated);
    _currentUser = updated;
    _safeNotify();
  }

  /// Xóa tài khoản hiện tại.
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
    String? displayName,
    String? healthGoal,
    double? heightCm,
    double? weightKg,
    int? age,
    DateTime? birthDate,
    String? activityLevel,
    int? dailyCalorieGoal,
    String? gender,
    double? targetWeightKg,
    bool clearTargetWeight = false,
    String? avatarPath,
    String? avatarBase64,
    bool recordWeightMetric = false,
  }) async {
    final user = _currentUser;
    if (user == null) {
      throw const AuthException('Bạn cần đăng nhập để cập nhật thông tin.');
    }

    final name = fullName?.trim();
    if (name != null && name.isEmpty) {
      throw const AuthException('Họ và tên không được để trống.');
    }
    final nick = displayName?.trim();
    if (nick != null && nick.isEmpty) {
      throw const AuthException('Tên hiển thị không được để trống.');
    }

    final updated = user.copyWith(
      fullName: name,
      displayName: nick,
      healthGoal: healthGoal,
      heightCm: heightCm,
      weightKg: weightKg,
      age: age,
      birthDate: birthDate,
      activityLevel: activityLevel,
      dailyCalorieGoal: dailyCalorieGoal,
      gender: gender,
      targetWeightKg: targetWeightKg,
      clearTargetWeight: clearTargetWeight,
      avatarPath: avatarPath,
      avatarBase64: avatarBase64,
    );
    await _accounts.update(updated);
    _currentUser = updated;
    unawaited(_sync.pushUserProfile(updated));

    HealthMetric? newWeightMetric;
    if (weightKg != null && (recordWeightMetric || weightKg != user.weightKg)) {
      newWeightMetric = HealthMetric(
        id: 'metric-weight-${DateTime.now().microsecondsSinceEpoch}',
        userId: updated.id,
        type: HealthMetricType.weight,
        value: weightKg,
        recordedAt: DateTime.now(),
        note: recordWeightMetric
            ? 'Chỉ số khởi tạo từ hồ sơ'
            : 'Cập nhật từ hồ sơ cá nhân',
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
        return e.message ?? 'Không thể xác thực tài khoản (${e.code}).';
    }
  }

  /// Kiểm tra định dạng email ở mức cơ bản.
  static bool isValidEmail(String email) {
    final pattern = RegExp(r'^[\w.+-]+@[\w-]+\.[\w.-]{2,}$');
    return pattern.hasMatch(email.trim());
  }

  /// Độ trễ giả lập cho thao tác cục bộ. Đặt bằng 0 khi chạy kiểm thử.
  static Duration simulatedLatency = const Duration(milliseconds: 350);

  Future<void> _delay() {
    if (simulatedLatency == Duration.zero) return Future.value();
    return Future.delayed(simulatedLatency);
  }
}
