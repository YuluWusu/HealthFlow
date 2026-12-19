import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/app_settings_store.dart';
import '../theme/app_theme.dart';

/// Các nhóm quyền nhạy cảm cần giải thích rõ cho người dùng ở lần truy cập đầu tiên.
enum AppPermissionKind {
  photos(
    key: 'perm_explained_photos',
    icon: Icons.photo_library_rounded,
    color: AppTheme.blue,
    title: 'Cho phép truy cập Thư viện ảnh',
    description:
        'HealthFlow chỉ sử dụng thư viện ảnh khi bạn chủ động chọn ảnh đại diện, nhận diện món ăn hoặc đính kèm ảnh vào nhật ký.',
  ),
  camera(
    key: 'perm_explained_camera',
    icon: Icons.camera_alt_rounded,
    color: AppTheme.primary,
    title: 'Cho phép sử dụng Máy ảnh',
    description:
        'HealthFlow cần quyền máy ảnh để bạn chụp ảnh món ăn, ảnh đại diện, quét mã vạch sản phẩm hoặc chụp bảng giá trị dinh dưỡng trên bao bì.',
  ),
  notifications(
    key: 'perm_explained_notifications',
    icon: Icons.notifications_active_rounded,
    color: AppTheme.orange,
    title: 'Cho phép gửi Thông báo nhắc nhở',
    description:
        'HealthFlow sẽ gửi lời nhắc uống nước, giờ ăn các bữa và lịch đo chỉ số sức khỏe đúng khung giờ bạn đã chọn.',
  );

  const AppPermissionKind({
    required this.key,
    required this.icon,
    required this.color,
    required this.title,
    required this.description,
  });

  final String key;
  final IconData icon;
  final Color color;
  final String title;
  final String description;
}

/// Dịch vụ hiển thị lời xin phép thân thiện ở lần đầu tiên người dùng kích hoạt
/// Thư viện ảnh, Máy ảnh hoặc Thông báo trước khi gọi hộp thoại hệ điều hành.
class PermissionPromptService {
  const PermissionPromptService._();

  static Future<bool> _hasAcceptedBefore(AppPermissionKind kind) async {
    try {
      final fromDb = await AppSettingsStore.instance.getBool(kind.key);
      if (fromDb == true) return true;
    } catch (_) {}
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(kind.key) ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> _markAccepted(AppPermissionKind kind) async {
    try {
      await AppSettingsStore.instance.setBool(kind.key, true);
    } catch (_) {}
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(kind.key, true);
    } catch (_) {}
  }

  /// Trả về `true` nếu người dùng đồng ý tiếp tục (hoặc đã đồng ý ở lần trước).
  static Future<bool> ensureExplained(
    BuildContext context,
    AppPermissionKind kind,
  ) async {
    if (await _hasAcceptedBefore(kind)) return true;
    if (!context.mounted) return false;

    final allowed = await showModalBottomSheet<bool>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (sheetContext) {
        final textPrimary = AppTheme.textPrimaryOf(sheetContext);
        final textSecondary = AppTheme.textSecondaryOf(sheetContext);
        return Padding(
          padding: const EdgeInsets.fromLTRB(24, 14, 24, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: textSecondary.withValues(alpha: 0.3),
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              const SizedBox(height: 22),
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: kind.color.withValues(alpha: 0.14),
                  shape: BoxShape.circle,
                ),
                child: Icon(kind.icon, size: 32, color: kind.color),
              ),
              const SizedBox(height: 18),
              Text(
                kind.title,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: textPrimary,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                kind.description,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13.5,
                  height: 1.5,
                  color: textSecondary,
                ),
              ),
              const SizedBox(height: 24),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.of(sheetContext).pop(false),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: const Text('Để sau'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () => Navigator.of(sheetContext).pop(true),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.primary,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: const Text(
                        'Cho phép',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );

    if (allowed == true) {
      await _markAccepted(kind);
      return true;
    }
    return false;
  }
}
