import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart' as fb_auth;
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

/// Khởi tạo Firebase an toàn cho toàn bộ ứng dụng.
///
/// Nếu dự án chưa gắn file cấu hình `google-services.json` / `firebase_options.dart`
/// hoặc đang chạy trong môi trường unit test không có plugin gốc, ứng dụng vẫn
/// khởi động bình thường ở chế độ SQLite offline thay vì bị crash.
class FirebaseBootstrap {
  FirebaseBootstrap._();

  static bool _initialized = false;
  static bool _available = false;
  static String? _lastError;

  static bool get isInitialized => _initialized;
  static bool get isAvailable => _available;
  static String? get lastError => _lastError;

  static fb_auth.FirebaseAuth? get auth =>
      _available ? fb_auth.FirebaseAuth.instance : null;

  static FirebaseFirestore? get firestore =>
      _available ? FirebaseFirestore.instance : null;

  /// Khởi tạo Firebase một lần ở `main()`.
  ///
  /// Sau khi chạy `flutterfire configure`, có thể truyền
  /// `options: DefaultFirebaseOptions.currentPlatform` vào hàm này.
  static Future<bool> init({FirebaseOptions? options}) async {
    if (_initialized) return _available;
    _initialized = true;

    try {
      if (Firebase.apps.isNotEmpty) {
        _available = true;
        _lastError = null;
        return true;
      }

      if (options != null) {
        await Firebase.initializeApp(options: options);
      } else {
        await Firebase.initializeApp();
      }
      _available = true;
      _lastError = null;
      if (kDebugMode) {
        debugPrint('FirebaseBootstrap: Khởi tạo Firebase thành công.');
      }
    } catch (e) {
      _available = false;
      _lastError = e.toString();
      if (kDebugMode) {
        debugPrint(
          'FirebaseBootstrap: Chưa kết nối Firebase (chạy SQLite cục bộ): ${e.runtimeType}',
        );
      }
    }
    return _available;
  }

  /// Dùng cho kiểm thử để đặt lại trạng thái khởi tạo.
  @visibleForTesting
  static void resetForTest() {
    _initialized = false;
    _available = false;
    _lastError = null;
  }
}
