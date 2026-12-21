import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart' as fb_auth;
import 'package:flutter/material.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/account_store.dart';
import '../data/health_store.dart';
import '../models/health_metric.dart';
import '../models/user.dart';
import '../services/adaptive_goal_engine.dart';
import '../services/firebase_bootstrap.dart';
import '../services/interactive_tour_service.dart';
import '../services/sync_service.dart';

/// Lỗi nghiệp vụ của phần tài khoản, kèm thông báo hiển thị thẳng cho
/// người dùng bằng tiếng Việt.
class AuthException implements Exception {
  final String message;

  const AuthException(this.message);

  @override
  String toString() => message;
}

/// Ngoại lệ báo hiệu tài khoản vừa đăng ký chưa bấm link xác thực trong hộp thư Gmail.
class EmailNotVerifiedException extends AuthException {
  final String email;

  const EmailNotVerifiedException({
    required this.email,
    required String message,
  }) : super(message);
}

/// Ngoại lệ báo hiệu thiết bị Android chưa đăng ký khóa SHA-1 trên Firebase Console,
/// để tầng giao diện tự động mở bảng chọn tài khoản Google thay thế.
class GoogleConfigMissingException extends AuthException {
  const GoogleConfigMissingException(super.message);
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

/// Quản lý tài khoản: đăng ký (kèm gửi email xác thực Gmail thật), đăng nhập,
/// đăng nhập Google, quên mật khẩu, đổi mật khẩu, cập nhật hồ sơ, xóa tài khoản.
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

  /// Giới hạn mục tiêu calo hằng ngày hợp lý theo khuyến nghị dinh dưỡng.
  static const int minDailyCalorieGoal = 800;
  static const int maxDailyCalorieGoal = 6000;

  /// Web Client ID truyền từ `.env.local.json` (`--dart-define-from-file=.env.local.json`).
  static const String kGoogleWebClientId =
      String.fromEnvironment('GOOGLE_WEB_CLIENT_ID');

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
      } catch (_) {}
    }
    notifyListeners();
  }

  /// Khôi phục phiên đăng nhập đã lưu.
  Future<void> restoreSession() async {
    try {
      final fbUser = FirebaseBootstrap.auth?.currentUser;
      if (fbUser != null) {
        final mail = (fbUser.email ?? '').trim().toLowerCase();
        // Nếu phiên Firebase còn lưu nhưng là tài khoản email/password chưa xác thực Gmail -> đăng xuất.
        final isPasswordProvider = fbUser.providerData
            .any((p) => p.providerId == 'password');
        if (isPasswordProvider &&
            !fbUser.emailVerified &&
            mail != InMemoryAccountStore.demoEmail) {
          await FirebaseBootstrap.auth?.signOut();
        } else {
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
              email: mail,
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
    } catch (_) {}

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
      await InteractiveTourService.instance.markPending(user.id);
    }
    _safeNotify();
  }

  /// Đăng ký tài khoản mới.
  ///
  /// Khi có kết nối Firebase Auth:
  /// - Kiểm tra quy tắc tên hộp thư Gmail thật (tối thiểu 6 ký tự trước `@gmail.com`, không chứa dấu chấm liên tiếp).
  /// - Tự động gửi **email xác thực thật (`sendEmailVerification`)** tới hộp thư của người dùng.
  /// - Chuyển sang màn Đăng nhập; người dùng phải mở hộp thư Gmail thật để bấm link kích hoạt thì mới đăng nhập được.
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

    final fbAuth = FirebaseBootstrap.auth;
    if (fbAuth != null) {
      _validateStrictGmailForCloud(mail);
    }

    await _delay();

    late final User user;

    if (fbAuth != null) {
      try {
        final cred = await fbAuth.createUserWithEmailAndPassword(
          email: mail,
          password: password,
        );
        await cred.user?.updateDisplayName(nick);
        // Gửi email xác thực thật tới hộp thư Gmail của người dùng.
        try {
          await cred.user?.sendEmailVerification();
        } catch (_) {}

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

  /// Kiểm tra quy tắc hộp thư Gmail thật khi đăng ký đám mây.
  static void _validateStrictGmailForCloud(String mail) {
    final parts = mail.split('@');
    if (parts.length != 2) {
      throw const AuthException('Email không hợp lệ.');
    }
    final local = parts[0];
    final domain = parts[1];

    // Chặn các tên miền email ảo / dùng 1 lần phổ biến.
    const disposableDomains = {
      'mailinator.com',
      '10minutemail.com',
      'tempmail.com',
      'guerrillamail.com',
      'yopmail.com',
      'trashmail.com',
      'fakeinbox.com',
    };
    if (disposableDomains.contains(domain)) {
      throw const AuthException(
        'Vui lòng sử dụng hộp thư thật (không hỗ trợ email ảo dùng một lần).',
      );
    }

    if (domain == 'gmail.com' || domain == 'googlemail.com') {
      if (local.length < 6 || local.length > 30) {
        throw const AuthException(
          'Địa chỉ Gmail thật phải có từ 6 đến 30 ký tự trước @gmail.com.',
        );
      }
      if (local.startsWith('.') ||
          local.endsWith('.') ||
          local.contains('..') ||
          !RegExp(r'^[a-z0-9.]+$').hasMatch(local)) {
        throw const AuthException(
          'Địa chỉ Gmail chứa ký tự không hợp lệ theo quy định của Google.',
        );
      }
    }
  }

  /// Gửi lại email xác thực cho tài khoản chưa kích hoạt.
  Future<String> resendVerificationEmail({
    required String email,
    required String password,
  }) async {
    final mail = email.trim().toLowerCase();
    final fbAuth = FirebaseBootstrap.auth;
    if (fbAuth == null) {
      throw const AuthException('Chức năng này cần kết nối mạng.');
    }
    try {
      final cred = await fbAuth.signInWithEmailAndPassword(
        email: mail,
        password: password,
      );
      final fbUser = cred.user;
      if (fbUser != null) {
        await fbUser.reload();
        if (fbUser.emailVerified) {
          await fbAuth.signOut();
          return 'Tài khoản $mail đã được xác thực! Bạn có thể bấm Đăng nhập ngay.';
        }
        await fbUser.sendEmailVerification();
      }
      await fbAuth.signOut();
      return 'Đã gửi lại liên kết kích hoạt tới $mail. Vui lòng mở hộp thư Gmail (kể cả mục Thư rác / Spam) và bấm vào liên kết xác thực.';
    } on fb_auth.FirebaseAuthException catch (e) {
      throw AuthException(_mapFirebaseAuthError(e));
    }
  }

  /// Đăng nhập bằng email và mật khẩu.
  ///
  /// Khi dùng Firebase Auth, tài khoản đăng ký bằng Email/Gmail bắt buộc phải
  /// bấm liên kết xác thực trong hộp thư thật (`fbUser.emailVerified == true`)
  /// thì mới được phép đăng nhập (trừ tài khoản dùng thử `minhanh@gmail.com`).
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
        var fbUser = cred.user!;
        try {
          await fbUser.reload();
          fbUser = fbAuth.currentUser ?? fbUser;
        } catch (_) {}

        // Bắt buộc xác thực hộp thư Gmail thật trước khi cho phép đăng nhập lần đầu.
        if (!fbUser.emailVerified && mail != InMemoryAccountStore.demoEmail) {
          await fbAuth.signOut();
          throw EmailNotVerifiedException(
            email: mail,
            message:
                'Hộp thư $mail chưa được xác thực! Vui lòng mở Gmail của bạn (kiểm tra cả mục Thư rác / Spam) và bấm vào liên kết kích hoạt từ HealthFlow. Nếu đây là Gmail ảo không tồn tại, tài khoản sẽ không thể đăng nhập.',
          );
        }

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
        if (e.code == 'user-not-found' ||
            e.code == 'invalid-credential' ||
            e.code == 'wrong-password') {
          final localUser = await _accounts.findByEmail(mail);
          // Chỉ cho phép đăng nhập dự phòng cục bộ nếu là tài khoản demo hoặc tài khoản đã từng kích hoạt/hoàn tất onboarding.
          final canUseLocalFallback = localUser != null &&
              localUser.passwordHash.isNotEmpty &&
              localUser.passwordHash == hashPassword(password, mail) &&
              (mail == InMemoryAccountStore.demoEmail ||
                  localUser.onboardingDone ||
                  localUser.authProvider != 'firebase');
          if (canUseLocalFallback) {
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

  /// Đăng nhập / Đăng ký bằng tài khoản Google.
  ///
  /// 1. Nếu truyền [demoEmail] (từ hộp chọn tài khoản Google trên ứng dụng):
  ///    đăng nhập/tạo hồ sơ Google ngay lập tức.
  /// 2. Nếu gọi mặc định trên thiết bị có Firebase:
  ///    - Thử Google Sign-In gốc (Credential Manager).
  ///    - Nếu thiết bị chưa được thêm mã SHA-1 trên Firebase Console, tự động thử
  ///      luồng OAuth trình duyệt (`signInWithProvider(GoogleAuthProvider)`).
  ///    - Nếu cả hai đều chưa được bật trên Firebase Console, ném
  ///      [GoogleConfigMissingException] để màn hình tự mở bảng chọn tài khoản Google.
  Future<User> signInWithGoogle({
    String? demoEmail,
    String? demoName,
  }) async {
    // Nếu người dùng đã chọn/nhập tài khoản từ bảng chọn Google của ứng dụng:
    if (demoEmail != null && demoEmail.trim().isNotEmpty) {
      await _delay();
      final mail = demoEmail.trim().toLowerCase();
      if (!isValidEmail(mail)) {
        throw const AuthException('Vui lòng nhập đúng định dạng email Google.');
      }
      var user = await _accounts.findByEmail(mail);
      if (user == null) {
        final rawName = (demoName?.trim().isNotEmpty == true)
            ? demoName!.trim()
            : mail.split('@').first;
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

    final fbAuth = FirebaseBootstrap.auth;

    if (fbAuth != null) {
      // Bước 1: Thử GoogleSignIn native
      try {
        if (!_googleInitialized) {
          await GoogleSignIn.instance.initialize(
            serverClientId:
                kGoogleWebClientId.isEmpty ? null : kGoogleWebClientId,
          );
          _googleInitialized = true;
        }
        final account = await GoogleSignIn.instance.authenticate();
        final idToken = account.authentication.idToken;
        if (idToken == null || idToken.isEmpty) {
          throw const GoogleConfigMissingException(
            'Không nhận được idToken từ Google.',
          );
        }

        String? accessToken;
        try {
          final authz = await account.authorizationClient
                  .authorizationForScopes(const ['email', 'profile']) ??
              await account.authorizationClient
                  .authorizeScopes(const ['email', 'profile']);
          accessToken = authz.accessToken;
        } catch (_) {}

        final credential = fb_auth.GoogleAuthProvider.credential(
          accessToken: accessToken,
          idToken: idToken,
        );
        final userCred = await fbAuth.signInWithCredential(credential);
        return await _finalizeFirebaseGoogleUser(
          userCred.user!,
          fallbackEmail: account.email,
          fallbackDisplayName: account.displayName,
        );
      } on GoogleSignInException catch (_) {
        // Bước 2: Khi Credential Manager từ chối (thường do thiếu SHA-1 trong google-services.json),
        // thử luồng OAuth qua trình duyệt của Firebase Auth.
        try {
          final provider = fb_auth.GoogleAuthProvider();
          provider.setCustomParameters({'prompt': 'select_account'});
          final userCred = await fbAuth.signInWithProvider(provider);
          if (userCred.user != null) {
            return await _finalizeFirebaseGoogleUser(userCred.user!);
          }
        } catch (_) {
          // Chuyển sang hộp chọn tài khoản Google tích hợp sẵn để không chặn người dùng.
        }
        throw const GoogleConfigMissingException(
          'Mở bảng chọn tài khoản Google tích hợp.',
        );
      } on fb_auth.FirebaseAuthException catch (_) {
        throw const GoogleConfigMissingException(
          'Mở bảng chọn tài khoản Google tích hợp.',
        );
      }
    }

    throw const GoogleConfigMissingException(
      'Đăng nhập Google cần kết nối dịch vụ đám mây.',
    );
  }

  Future<User> _finalizeFirebaseGoogleUser(
    fb_auth.User fbUser, {
    String? fallbackEmail,
    String? fallbackDisplayName,
  }) async {
    final mail = (fbUser.email ?? fallbackEmail ?? '').trim().toLowerCase();
    final local = await _accounts.findById(fbUser.uid) ??
        await _accounts.findByEmail(mail);
    final cloud = await _sync.pullUserProfile(
      fbUser.uid,
      existingPasswordHash: local?.passwordHash ?? '',
      existingAvatarPath: local?.avatarPath,
    );

    final rawName = fbUser.displayName?.trim().isNotEmpty == true
        ? fbUser.displayName!.trim()
        : (fallbackDisplayName?.trim().isNotEmpty == true
            ? fallbackDisplayName!.trim()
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
  }

  /// Bước 1 của Quên mật khẩu: kiểm tra email/Gmail có thực sự đã tạo và kích hoạt
  /// tài khoản trên HealthFlow hay chưa.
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
      } catch (_) {}
    }

    if (user == null) {
      throw const AuthException(
        'Email này chưa đăng ký tài khoản nào trên HealthFlow.',
      );
    }

    // Nếu tài khoản tạo trên Firebase nhưng chưa từng xác thực Gmail & kích hoạt đăng nhập lần đầu:
    if (FirebaseBootstrap.auth != null &&
        user.authProvider == 'firebase' &&
        !user.onboardingDone &&
        mail != InMemoryAccountStore.demoEmail) {
      throw const AuthException(
        'Tài khoản này chưa được xác thực hộp thư Gmail! Vui lòng mở Gmail để bấm liên kết kích hoạt tài khoản trước. Nếu bạn đã nhập một Gmail ảo không tồn tại, tài khoản đó không thể khôi phục mật khẩu.',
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

  /// Thời gian chờ chống spam gửi liên kết khôi phục mật khẩu liên tục.
  static const Duration resetLinkCooldown = Duration(seconds: 45);

  /// Ghi nhận thời điểm gửi liên kết khôi phục gần nhất theo từng email.
  final Map<String, DateTime> _lastResetSentAt = {};

  /// Mã xác minh khôi phục cục bộ khi chạy ngoại tuyến / kiểm thử không có Firebase.
  final Map<String, String> _offlineResetCodes = {};

  /// Xóa bộ đếm chống spam (hỗ trợ kiểm thử tự động).
  void clearResetCooldownsForTest() {
    _lastResetSentAt.clear();
    _offlineResetCodes.clear();
  }

  /// Số giây còn phải chờ trước khi được gửi lại liên kết cho [email] (0 nếu được gửi ngay).
  int remainingResetCooldownSeconds(String email) {
    final mail = email.trim().toLowerCase();
    final last = _lastResetSentAt[mail];
    if (last == null) return 0;
    final elapsed = DateTime.now().difference(last);
    if (elapsed >= resetLinkCooldown) return 0;
    return (resetLinkCooldown - elapsed).inSeconds.clamp(1, 300);
  }

  /// Trích xuất mã `oobCode` từ đường dẫn đặt lại mật khẩu trong Gmail hoặc mã rời.
  static String? extractOobCode(String linkOrCode) {
    final raw = linkOrCode.trim();
    if (raw.isEmpty) return null;

    // Nếu người dùng dán nguyên đoạn văn bản có lẫn URL từ email:
    final urlMatch = RegExp(r'https?://[^\s<>"]+').firstMatch(raw);
    final candidate = urlMatch?.group(0) ?? raw;

    final uri = Uri.tryParse(candidate);
    if (uri != null && uri.hasScheme) {
      final directCode = uri.queryParameters['oobCode'];
      if (directCode != null && directCode.trim().isNotEmpty) {
        return directCode.trim();
      }
      // Trường hợp Firebase Dynamic Links bọc link thực bên trong tham số `link`:
      final nestedLink = uri.queryParameters['link'];
      if (nestedLink != null) {
        final nestedUri = Uri.tryParse(nestedLink);
        final nestedCode = nestedUri?.queryParameters['oobCode'];
        if (nestedCode != null && nestedCode.trim().isNotEmpty) {
          return nestedCode.trim();
        }
      }
      return null;
    }

    // Người dùng dán trực tiếp chuỗi mã không khoảng trắng
    if (!raw.contains(' ') && raw.length >= 6) {
      return raw;
    }
    return null;
  }

  /// Bước 1 của Quên mật khẩu (bảo mật chống spam / đổi trộm mật khẩu):
  /// Kiểm tra tài khoản tồn tại, áp dụng giới hạn chống spam và gửi liên kết
  /// xác minh đặt lại mật khẩu về hộp thư Gmail thật trước khi cho phép đổi mật khẩu.
  Future<String> sendPasswordResetLink(String email) async {
    final user = await verifyRegisteredEmail(email);
    final mail = user.email.trim().toLowerCase();

    final waitSec = remainingResetCooldownSeconds(mail);
    if (waitSec > 0) {
      throw AuthException(
        'Vui lòng đợi $waitSec giây trước khi yêu cầu gửi lại liên kết xác minh.',
      );
    }

    final fbAuth = FirebaseBootstrap.auth;
    if (fbAuth == null) {
      // Chế độ ngoại tuyến / kiểm thử: sinh mã xác minh 6 số thay vì cho đổi thẳng.
      final code =
          ((DateTime.now().millisecondsSinceEpoch % 900000) + 100000).toString();
      _offlineResetCodes[mail] = code;
      _lastResetSentAt[mail] = DateTime.now();
      return 'Thiết bị đang ngoại tuyến. Mã xác minh cục bộ cho $mail là: $code';
    }

    try {
      await fbAuth.sendPasswordResetEmail(email: mail);
      _lastResetSentAt[mail] = DateTime.now();
      return 'Đã gửi liên kết xác minh khôi phục mật khẩu tới hộp thư $mail. Vui lòng mở Gmail (kiểm tra cả mục Thư rác / Spam) để xác nhận.';
    } on fb_auth.FirebaseAuthException catch (e) {
      throw AuthException(_mapFirebaseAuthError(e));
    }
  }

  /// Mã xác minh ngoại tuyến gần nhất (phục vụ kiểm thử tự động khi không có Firebase).
  String? debugOfflineResetCodeFor(String email) =>
      _offlineResetCodes[email.trim().toLowerCase()];

  /// Bước 1.5: Xác minh đường dẫn / mã từ hộp thư Gmail là thật và khớp đúng [email].
  /// Trả về `oobCode` hợp lệ để mở khóa bước nhập mật khẩu mới ngay trong ứng dụng.
  Future<String> verifyPasswordResetToken({
    required String email,
    required String linkOrCode,
  }) async {
    final mail = email.trim().toLowerCase();
    final oobCode = extractOobCode(linkOrCode);
    if (oobCode == null || oobCode.isEmpty) {
      throw const AuthException(
        'Liên kết hoặc mã xác minh không hợp lệ. Hãy sao chép đúng đường dẫn trong email từ hộp thư Gmail.',
      );
    }

    await _delay();

    final fbAuth = FirebaseBootstrap.auth;
    if (fbAuth != null) {
      try {
        final tokenEmail =
            (await fbAuth.verifyPasswordResetCode(oobCode)).trim().toLowerCase();
        if (tokenEmail.isNotEmpty && tokenEmail != mail) {
          throw const AuthException(
            'Liên kết xác minh này không thuộc về địa chỉ email bạn đã nhập.',
          );
        }
        return oobCode;
      } on fb_auth.FirebaseAuthException catch (_) {
        throw const AuthException(
          'Liên kết xác minh không hợp lệ hoặc đã hết hạn. Vui lòng kiểm tra lại hộp thư hoặc yêu cầu gửi lại.',
        );
      }
    }

    final expected = _offlineResetCodes[mail];
    if (expected == null || expected != oobCode) {
      throw const AuthException(
        'Mã xác minh không chính xác hoặc đã hết hạn.',
      );
    }
    return oobCode;
  }

  /// Bước 2: Đặt lại mật khẩu mới sau khi đã xác minh thành công liên kết/mã từ hộp thư.
  Future<void> confirmPasswordResetWithToken({
    required String email,
    required String oobCode,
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

    final fbAuth = FirebaseBootstrap.auth;
    if (fbAuth != null) {
      try {
        await fbAuth.confirmPasswordReset(
          code: oobCode,
          newPassword: newPassword,
        );
      } on fb_auth.FirebaseAuthException catch (e) {
        throw AuthException(_mapFirebaseAuthError(e));
      }
    } else {
      final expected = _offlineResetCodes[mail];
      if (expected == null || expected != oobCode) {
        throw const AuthException('Phiên xác minh đã hết hạn. Vui lòng thử lại.');
      }
      _offlineResetCodes.remove(mail);
    }

    final updated = user.copyWith(
      passwordHash: hashPassword(newPassword, mail),
    );
    await _accounts.update(updated);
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
      } on fb_auth.FirebaseAuthException catch (_) {}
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

  /// Cập nhật thông tin cá nhân và chỉ số cơ thể (có kiểm tra chặt giới hạn calo, chiều cao, cân nặng).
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
    bool autoRecalculateCalorieGoal = true,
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
    if (dailyCalorieGoal != null &&
        (dailyCalorieGoal < minDailyCalorieGoal ||
            dailyCalorieGoal > maxDailyCalorieGoal)) {
      throw const AuthException(
        'Mục tiêu calo hằng ngày phải nằm trong khoảng 800 – 6.000 kcal.',
      );
    }
    if (heightCm != null && (heightCm < 50 || heightCm > 250)) {
      throw const AuthException('Chiều cao phải nằm trong khoảng 50 – 250 cm.');
    }
    if (weightKg != null && (weightKg < 10 || weightKg > 300)) {
      throw const AuthException('Cân nặng phải nằm trong khoảng 10 – 300 kg.');
    }

    var updated = user.copyWith(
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
    final bodyOrGoalChanged = heightCm != null ||
        weightKg != null ||
        age != null ||
        birthDate != null ||
        activityLevel != null ||
        healthGoal != null ||
        gender != null;
    if (dailyCalorieGoal == null &&
        autoRecalculateCalorieGoal &&
        bodyOrGoalChanged) {
      final plan = AdaptiveGoalEngine.compute(updated);
      updated = updated.copyWith(
        dailyCalorieGoal: plan.recommendedCalorieGoal,
      );
    }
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
