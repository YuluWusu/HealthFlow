// ignore_for_file: deprecated_member_use

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/app_scope.dart';
import '../data/app_settings_store.dart';
import '../data/auth_repository.dart';
import '../data/auth_scope.dart';
import '../design_system/design_system.dart';
import '../models/user.dart';
import '../services/audio_service.dart';
import '../services/demo_seed_service.dart';
import '../services/firebase_bootstrap.dart';
import '../services/interactive_tour_service.dart';
import '../services/notification_service.dart';
import '../services/permission_prompt_service.dart';
import '../services/sync_service.dart';
import '../services/theme_service.dart';
import '../theme/app_theme.dart';
import '../widgets/adaptive_layout.dart';
import '../widgets/app_card.dart';
import '../widgets/error_banner.dart';
import '../widgets/user_avatar.dart';
import 'about_app_screen.dart';
import 'about_team_screen.dart';
import 'health_goal_screen.dart';
import 'help_support_screen.dart';
import 'meal_reminder_sheet.dart';
import 'profile_detail_screen.dart';

/// Màn hình cài đặt tài khoản, đồng bộ dữ liệu, quyền truy cập, nhắc nhở và bảo mật.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = AuthScope.of(context);
    final user = auth.currentUser;

    if (user == null) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    final isLandscape = AdaptiveLayout.isLandscape(context);

    final accountAndSyncColumn = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _ProfileHeader(
          user: user,
          onEdit: () => _editDisplayName(context, user),
        ),
        const SizedBox(height: 20),
        const _SectionLabel('Tài khoản'),
        AppCard(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            children: [
              SettingsTile(
                icon: Icons.person_outline_rounded,
                title: 'Thông tin cá nhân',
                subtitle: '${user.fullName} · Ngày sinh, giới tính',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const ProfileDetailScreen(),
                  ),
                ),
              ),
              const Divider(height: 1, indent: 64),
              SettingsTile(
                icon: Icons.flag_outlined,
                title: 'Mục tiêu sức khỏe',
                subtitle:
                    '${user.healthGoal} · ${user.dailyCalorieGoal} kcal/ngày',
                iconColor: AppTheme.blue,
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const HealthGoalScreen(),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        const _SectionLabel('Đồng bộ dữ liệu'),
        _CloudSyncCard(user: user),
      ],
    );

    final preferencesAndSecurityColumn = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _SectionLabel('Giao diện & Nhắc nhở'),
        AppCard(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            children: [
              _NotificationSwitchTile(),
              const Divider(height: 1, indent: 64),
              SettingsTile(
                icon: Icons.alarm_rounded,
                title: 'Nhắc giờ ăn & uống nước',
                subtitle: 'Đặt lịch nhắc theo từng bữa hằng ngày',
                iconColor: AppTheme.primary,
                onTap: () => showMealReminderSheet(context),
              ),
              const Divider(height: 1, indent: 64),
              _SoundSwitchTile(),
              const Divider(height: 1, indent: 64),
              _ThemeModeTile(),
            ],
          ),
        ),
        const SizedBox(height: 20),
        const _SectionLabel('Bảo mật và hỗ trợ'),
        AppCard(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            children: [
              SettingsTile(
                icon: Icons.lock_outline_rounded,
                title: 'Đổi mật khẩu',
                subtitle:
                    user.authProvider == 'google' && user.passwordHash.isEmpty
                        ? 'Được quản lý qua tài khoản Google'
                        : 'Cập nhật mật khẩu đăng nhập',
                iconColor: AppTheme.purple,
                showChevron: false,
                onTap: () => _changePassword(context, user),
              ),
              const Divider(height: 1, indent: 64),
              SettingsTile(
                icon: Icons.info_outline_rounded,
                title: 'Thông tin ứng dụng',
                subtitle: 'Giới thiệu tính năng & hướng dẫn sử dụng',
                iconColor: const Color(0xFF0D9488),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const AboutAppScreen(),
                  ),
                ),
              ),
              const Divider(height: 1, indent: 64),
              SettingsTile(
                icon: Icons.groups_rounded,
                title: 'Thông tin nhà sáng lập',
                subtitle: 'Đội ngũ sáng lập & Thông tin liên hệ',
                iconColor: AppTheme.primary,
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const AboutTeamScreen(),
                  ),
                ),
              ),
              const Divider(height: 1, indent: 64),
              SettingsTile(
                icon: Icons.public_rounded,
                title: 'Trang Web HealthFlow',
                subtitle: 'Trang giới thiệu dự án & liên kết tải ứng dụng',
                iconColor: AppTheme.blue,
                onTap: () => _openWebPortal(context),
              ),
              const Divider(height: 1, indent: 64),
              SettingsTile(
                icon: Icons.auto_fix_high_rounded,
                title: 'Nạp dữ liệu mẫu thực tế',
                subtitle: 'Tạo sẵn lịch sử 3 tuần để trải nghiệm nhanh',
                iconColor: AppTheme.orange,
                onTap: () => _seedDemoData(context, user),
              ),
              const Divider(height: 1, indent: 64),
              SettingsTile(
                icon: Icons.explore_outlined,
                title: 'Hướng dẫn tương tác',
                subtitle: 'Xem lại hướng dẫn sử dụng từng bước từ đầu',
                iconColor: AppTheme.orange,
                onTap: () {
                  AudioService().playTap();
                  InteractiveTourService.instance.replayTour(userId: user.id);
                },
              ),
              const Divider(height: 1, indent: 64),
              SettingsTile(
                icon: Icons.help_outline_rounded,
                title: 'Trợ giúp & hỗ trợ',
                subtitle: 'Gửi góp ý qua Gmail, câu hỏi thường gặp',
                iconColor: AppTheme.blue,
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const HelpSupportScreen(),
                  ),
                ),
              ),
              const Divider(height: 1, indent: 64),
              SettingsTile(
                icon: Icons.delete_forever_outlined,
                title: 'Xóa tài khoản',
                subtitle: 'Xóa vĩnh viễn hồ sơ và dữ liệu cá nhân',
                isDestructive: true,
                showChevron: false,
                onTap: () => _confirmDeleteAccount(context, user),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        AppCard(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: SettingsTile(
            icon: Icons.logout_rounded,
            title: 'Đăng xuất',
            isDestructive: true,
            showChevron: false,
            onTap: () => _confirmLogout(context),
          ),
        ),
        const SizedBox(height: 20),
        Center(
          child: Text(
            'HealthFlow phiên bản $kHealthFlowVersion',
            style: TextStyle(
              fontSize: 11.5,
              color: AppTheme.textSecondaryOf(context),
            ),
          ),
        ),
      ],
    );

    return HFModuleBackdrop(
      accentColor: HFColors.primary,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: isLandscape
            ? null
            : AppBar(
                backgroundColor: Colors.transparent,
                title: Text(
                  'Cài đặt',
                  style: HFTypography.heading(context).copyWith(fontSize: 20),
                ),
              ),
        body: isLandscape
            ? SafeArea(
                left: false,
                child: AdaptiveTwoPane(
                  leftFlex: 5,
                  rightFlex: 6,
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                  left: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const InlineLandscapeHeader(
                        title: 'Cài đặt',
                        subtitle: 'Tài khoản, đồng bộ & tùy chọn cá nhân',
                        showBack: false,
                      ),
                      accountAndSyncColumn,
                    ],
                  ),
                  right: preferencesAndSecurityColumn,
                ),
              )
            : ListView(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
                children: [
                  accountAndSyncColumn,
                  const SizedBox(height: 20),
                  preferencesAndSecurityColumn,
                ],
              ),
      ),
    );
  }

  // ---------------------------------------------------------------------
  // Hộp thoại chỉnh sửa (tách StatefulWidget độc lập để quản lý vòng đời
  // TextEditingController & tránh lỗi `_dependents.isEmpty` khi đóng hộp thoại)
  // ---------------------------------------------------------------------

  Future<void> _editDisplayName(BuildContext context, User user) async {
    final auth = AuthScope.of(context, listen: false);
    final messenger = ScaffoldMessenger.of(context);

    final updated = await showDialog<bool>(
      context: context,
      builder: (_) => _EditDisplayNameDialog(
        auth: auth,
        initialDisplayName: user.effectiveDisplayName,
      ),
    );

    if (updated == true) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Đã cập nhật tên hiển thị.')),
      );
    }
  }

  Future<void> _changePassword(BuildContext context, User user) async {
    final auth = AuthScope.of(context, listen: false);
    final messenger = ScaffoldMessenger.of(context);

    final changed = await showDialog<bool>(
      context: context,
      builder: (_) => _ChangePasswordDialog(auth: auth),
    );

    if (changed == true) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Đã đổi mật khẩu thành công.')),
      );
    }
  }

  Future<void> _confirmDeleteAccount(BuildContext context, User user) async {
    final auth = AuthScope.of(context, listen: false);
    await showDialog<void>(
      context: context,
      builder: (_) => _DeleteAccountDialog(
        auth: auth,
        needsPassword: user.passwordHash.isNotEmpty,
      ),
    );
  }

  Future<void> _seedDemoData(BuildContext context, User user) async {
    AudioService().playTap();
    final app = AppScope.of(context);
    final auth = AuthScope.of(context, listen: false);
    final messenger = ScaffoldMessenger.of(context);
    messenger.showSnackBar(
      const SnackBar(content: Text('Đang nạp dữ liệu mẫu thực tế...')),
    );
    await DemoSeedService.ensureRichDemoData(
      user: user,
      appData: app,
      auth: auth,
      force: true,
    );
    AudioService().playSuccess();
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text('Đã nạp đầy đủ dữ liệu sức khỏe, bữa ăn và tập luyện!'),
        ),
      );
  }

  Future<void> _openWebPortal(BuildContext context) async {
    AudioService().playTap();
    final uri = Uri.parse(kHuitCalisthenicsWebUrl);
    final customLauncher = AboutTeamScreen.debugUrlLauncher;
    final launched = customLauncher != null
        ? await customLauncher(uri)
        : await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!launched && context.mounted) {
      await Clipboard.setData(
        const ClipboardData(text: kHuitCalisthenicsWebUrl),
      );
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Đã sao chép đường dẫn trang web vào bộ nhớ tạm.'),
          ),
        );
    }
  }

  Future<void> _confirmLogout(BuildContext context) async {
    final auth = AuthScope.of(context, listen: false);

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Đăng xuất'),
          content: Text(
            'Bạn có chắc muốn đăng xuất khỏi HealthFlow?',
            style: TextStyle(
              fontSize: 14,
              color: AppTheme.textSecondaryOf(dialogContext),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Hủy'),
            ),
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text(
                'Đăng xuất',
                style: TextStyle(color: AppTheme.danger),
              ),
            ),
          ],
        );
      },
    );

    if (confirmed != true) return;
    await auth.logout();
  }
}

class _EditDisplayNameDialog extends StatefulWidget {
  const _EditDisplayNameDialog({
    required this.auth,
    required this.initialDisplayName,
  });

  final AuthRepository auth;
  final String initialDisplayName;

  @override
  State<_EditDisplayNameDialog> createState() => _EditDisplayNameDialogState();
}

class _EditDisplayNameDialogState extends State<_EditDisplayNameDialog> {
  late final TextEditingController _nameController =
      TextEditingController(text: widget.initialDisplayName);
  bool _isSaving = false;
  String? _error;

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_isSaving) return;
    final value = _nameController.text.trim();
    if (value.isEmpty) {
      setState(() => _error = 'Tên hiển thị không được để trống.');
      return;
    }

    setState(() {
      _isSaving = true;
      _error = null;
    });

    try {
      await widget.auth.updateProfile(displayName: value);
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } on AuthException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _isSaving = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Có lỗi xảy ra, vui lòng thử lại.';
        _isSaving = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Đổi tên hiển thị'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Tên hiển thị dùng để chào hỏi ở Trang chủ và không làm thay đổi Họ tên đầy đủ của bạn.',
              style: TextStyle(
                fontSize: 12.5,
                color: AppTheme.textSecondaryOf(context),
              ),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _nameController,
              autofocus: true,
              enabled: !_isSaving,
              onChanged: (_) {
                if (_error != null) setState(() => _error = null);
              },
              onSubmitted: (_) => _submit(),
              decoration: const InputDecoration(
                labelText: 'Tên hiển thị',
                prefixIcon:
                    Icon(Icons.face_retouching_natural_rounded, size: 20),
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              ErrorBanner(message: _error!),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isSaving ? null : () => Navigator.of(context).pop(false),
          child: const Text('Hủy'),
        ),
        ElevatedButton(
          onPressed: _isSaving ? null : _submit,
          style: ElevatedButton.styleFrom(
            backgroundColor: AppTheme.primary,
            foregroundColor: Colors.white,
          ),
          child: _isSaving
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Text('Lưu'),
        ),
      ],
    );
  }
}

class _ChangePasswordDialog extends StatefulWidget {
  const _ChangePasswordDialog({required this.auth});

  final AuthRepository auth;

  @override
  State<_ChangePasswordDialog> createState() => _ChangePasswordDialogState();
}

class _ChangePasswordDialogState extends State<_ChangePasswordDialog> {
  final _currentController = TextEditingController();
  final _newController = TextEditingController();
  final _confirmController = TextEditingController();
  bool _isSubmitting = false;
  String? _error;

  @override
  void dispose() {
    _currentController.dispose();
    _newController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_isSubmitting) return;
    setState(() {
      _isSubmitting = true;
      _error = null;
    });
    try {
      await widget.auth.changePassword(
        currentPassword: _currentController.text,
        newPassword: _newController.text,
        confirmPassword: _confirmController.text,
      );
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } on AuthException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _isSubmitting = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Có lỗi xảy ra, vui lòng thử lại.';
        _isSubmitting = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Đổi mật khẩu'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _PasswordField(
              controller: _currentController,
              label: 'Mật khẩu hiện tại',
            ),
            const SizedBox(height: 14),
            _PasswordField(
              controller: _newController,
              label: 'Mật khẩu mới',
            ),
            const SizedBox(height: 14),
            _PasswordField(
              controller: _confirmController,
              label: 'Nhập lại mật khẩu mới',
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              ErrorBanner(message: _error!),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed:
              _isSubmitting ? null : () => Navigator.of(context).pop(false),
          child: const Text('Hủy'),
        ),
        ElevatedButton(
          onPressed: _isSubmitting ? null : _submit,
          style: ElevatedButton.styleFrom(
            backgroundColor: AppTheme.primary,
            foregroundColor: Colors.white,
          ),
          child: _isSubmitting
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Text('Đổi mật khẩu'),
        ),
      ],
    );
  }
}

class _DeleteAccountDialog extends StatefulWidget {
  const _DeleteAccountDialog({
    required this.auth,
    required this.needsPassword,
  });

  final AuthRepository auth;
  final bool needsPassword;

  @override
  State<_DeleteAccountDialog> createState() => _DeleteAccountDialogState();
}

class _DeleteAccountDialogState extends State<_DeleteAccountDialog> {
  final _passCtrl = TextEditingController();
  bool _isDeleting = false;
  String? _error;

  @override
  void dispose() {
    _passCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_isDeleting) return;
    setState(() {
      _isDeleting = true;
      _error = null;
    });
    try {
      await widget.auth.deleteCurrentAccount(
        confirmPassword: widget.needsPassword ? _passCtrl.text : null,
      );
      if (!mounted) return;
      Navigator.of(context).pop();
    } on AuthException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _isDeleting = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Không thể xóa tài khoản lúc này.';
        _isDeleting = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Xóa tài khoản'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Tài khoản và toàn bộ dữ liệu sức khỏe, bữa ăn sẽ bị xóa vĩnh viễn và không thể khôi phục.',
            style: TextStyle(
              fontSize: 13,
              color: AppTheme.textSecondaryOf(context),
            ),
          ),
          if (widget.needsPassword) ...[
            const SizedBox(height: 12),
            _PasswordField(
              controller: _passCtrl,
              label: 'Nhập mật khẩu để xác nhận',
            ),
          ],
          if (_error != null) ...[
            const SizedBox(height: 10),
            ErrorBanner(message: _error!),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: _isDeleting ? null : () => Navigator.of(context).pop(),
          child: const Text('Hủy'),
        ),
        TextButton(
          onPressed: _isDeleting ? null : _submit,
          child: const Text(
            'Xóa vĩnh viễn',
            style: TextStyle(
              color: AppTheme.danger,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ],
    );
  }
}

/// Thẻ quản lý đồng bộ & sao lưu dữ liệu thân thiện với người dùng.
class _CloudSyncCard extends StatefulWidget {
  const _CloudSyncCard({required this.user});

  final User user;

  @override
  State<_CloudSyncCard> createState() => _CloudSyncCardState();
}

class _CloudSyncCardState extends State<_CloudSyncCard> {
  SyncLogEntry? _lastLog;

  @override
  void initState() {
    super.initState();
    _loadLastLog();
  }

  Future<void> _loadLastLog() async {
    final entry = await SyncService.instance.lastSyncForUser(widget.user.id);
    if (mounted) setState(() => _lastLog = entry);
  }

  String _formatTime(DateTime time) {
    final d = time.day.toString().padLeft(2, '0');
    final m = time.month.toString().padLeft(2, '0');
    final h = time.hour.toString().padLeft(2, '0');
    final min = time.minute.toString().padLeft(2, '0');
    return '$h:$min · $d/$m/${time.year}';
  }

  Future<void> _backup() async {
    final auth = AuthScope.of(context, listen: false);
    final app = AppScope.of(context);
    final messenger = ScaffoldMessenger.of(context);
    await app.nutrition.syncPending(widget.user.id);
    final result = await SyncService.instance.syncAllForUser(
      widget.user,
      accountStore: auth.accountStore,
      health: app.health,
      workout: app.workout,
      nutrition: app.nutrition,
    );
    await _loadLastLog();
    if (!mounted) return;
    messenger.showSnackBar(SnackBar(content: Text(result.message)));
  }

  Future<void> _restore() async {
    final app = AppScope.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final result = await SyncService.instance.restoreForUser(
      widget.user,
      health: app.health,
      workout: app.workout,
      nutrition: app.nutrition,
    );
    await _loadLastLog();
    if (!mounted) return;
    messenger.showSnackBar(SnackBar(content: Text(result.message)));
  }

  Future<void> _showSyncHistory() async {
    final logs = await SyncService.instance.recentLogs(widget.user.id);
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        final textPrimary = AppTheme.textPrimaryOf(sheetContext);
        final textSecondary = AppTheme.textSecondaryOf(sheetContext);
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Lịch sử sao lưu dữ liệu',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: textPrimary,
                  ),
                ),
                const SizedBox(height: 10),
                if (logs.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 20),
                    child: Center(
                      child: Text(
                        'Chưa có lần đồng bộ nào.',
                        style: TextStyle(color: textSecondary),
                      ),
                    ),
                  )
                else
                  Flexible(
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: logs.length,
                      separatorBuilder: (_, _) => const Divider(height: 1),
                      itemBuilder: (_, i) {
                        final log = logs[i];
                        return ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: Icon(
                            log.isCloud
                                ? Icons.cloud_done_rounded
                                : Icons.check_circle_outline_rounded,
                            color: log.status == 'error'
                                ? AppTheme.danger
                                : (log.isCloud
                                    ? AppTheme.primary
                                    : AppTheme.blue),
                          ),
                          title: Text(
                            '${log.action == 'backup' ? 'Đã sao lưu' : 'Khôi phục dữ liệu'} · ${log.itemCount} mục',
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                              color: textPrimary,
                            ),
                          ),
                          subtitle: Text(
                            '${log.message}\n${_formatTime(log.createdAt)}',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: textSecondary,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: SyncService.instance,
      builder: (context, _) {
        final sync = SyncService.instance;
        final isCloudUser = FirebaseBootstrap.isAvailable &&
            FirebaseBootstrap.auth?.currentUser != null;

        final lastTime = sync.lastSyncedAt ?? _lastLog?.createdAt;
        final statusText = isCloudUser
            ? 'Đồng bộ đám mây đang hoạt động'
            : 'Dữ liệu đang được lưu trên thiết bị';
        final subtitleText = lastTime != null
            ? 'Cập nhật gần nhất: ${_formatTime(lastTime)}'
            : 'Tự động lưu an toàn các bữa ăn và chỉ số của bạn';

        return AppCard(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
                child: Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: isCloudUser
                            ? AppTheme.tintOf(
                                context,
                                AppTheme.lightGreen,
                                AppTheme.primary,
                              )
                            : AppTheme.tintOf(
                                context,
                                AppTheme.lightBlue,
                                AppTheme.blue,
                              ),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        isCloudUser
                            ? Icons.cloud_done_rounded
                            : Icons.verified_outlined,
                        color: isCloudUser ? AppTheme.primary : AppTheme.blue,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            statusText,
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.textPrimaryOf(context),
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            subtitleText,
                            style: TextStyle(
                              fontSize: 11.5,
                              color: AppTheme.textSecondaryOf(context),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1, indent: 64),
              SettingsTile(
                icon: Icons.sync_rounded,
                title: 'Đồng bộ dữ liệu ngay',
                subtitle: 'Sao lưu hồ sơ, nhật ký bữa ăn và chỉ số sức khỏe',
                iconColor: AppTheme.primary,
                showChevron: false,
                trailing: sync.isSyncing
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : null,
                onTap: sync.isSyncing ? null : _backup,
              ),
              const Divider(height: 1, indent: 64),
              SettingsTile(
                icon: Icons.cloud_download_outlined,
                title: 'Khôi phục dữ liệu',
                subtitle: 'Tải lại dữ liệu đã sao lưu từ tài khoản của bạn',
                iconColor: AppTheme.blue,
                showChevron: false,
                onTap: sync.isSyncing ? null : _restore,
              ),
              const Divider(height: 1, indent: 64),
              SettingsTile(
                icon: Icons.history_rounded,
                title: 'Lịch sử sao lưu',
                subtitle: _lastLog != null
                    ? _lastLog!.message
                    : 'Xem các lần đồng bộ dữ liệu gần đây',
                iconColor: AppTheme.purple,
                onTap: _showSyncHistory,
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Thẻ thông tin người dùng ở đầu màn hình cài đặt.
class _ProfileHeader extends StatelessWidget {
  final User user;
  final VoidCallback onEdit;

  const _ProfileHeader({required this.user, required this.onEdit});

  String get _providerLabel {
    switch (user.authProvider) {
      case 'google':
        return 'Google';
      case 'firebase':
        return 'Đã liên kết mây';
      default:
        return 'Tài khoản HealthFlow';
    }
  }

  @override
  Widget build(BuildContext context) {
    final showDistinctFullName =
        user.fullName.trim() != user.effectiveDisplayName;

    return HFGradientCard(
      radius: HFRadius.lg,
      padding: const EdgeInsets.all(18),
      gradient: HFColors.emeraldHeroGradient,
      glowColor: HFColors.deepEmerald,
      child: Row(
        children: [
          GestureDetector(
            onTap: () => _changeAvatar(context),
            child: Stack(
              children: [
                Container(
                  padding: const EdgeInsets.all(2.5),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.72),
                      width: 2,
                    ),
                  ),
                  child: CircleAvatar(
                    radius: 31,
                    backgroundColor: Colors.white.withValues(alpha: 0.18),
                    backgroundImage:
                        resolveUserAvatarImage(user, resizeWidth: 150),
                  ),
                ),
                Positioned(
                  right: 0,
                  bottom: 0,
                  child: Container(
                    width: 23,
                    height: 23,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: HFColors.deepEmerald,
                        width: 1.8,
                      ),
                    ),
                    child: const Icon(
                      Icons.camera_alt_rounded,
                      size: 12,
                      color: HFColors.deepEmerald,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  user.effectiveDisplayName,
                  style: HFTypography.heading(context, color: Colors.white)
                      .copyWith(fontSize: 17.5),
                ),
                if (showDistinctFullName) ...[
                  const SizedBox(height: 2),
                  Text(
                    'Họ tên: ${user.fullName}',
                    style: HFTypography.caption(
                      context,
                      color: Colors.white.withValues(alpha: 0.85),
                    ),
                  ),
                ],
                const SizedBox(height: 3),
                Text(
                  user.email,
                  style: HFTypography.caption(
                    context,
                    color: Colors.white.withValues(alpha: 0.82),
                  ),
                ),
                const SizedBox(height: 9),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.22),
                        borderRadius: HFRadius.full,
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.30),
                        ),
                      ),
                      child: Text(
                        user.healthGoal,
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.14),
                        borderRadius: HFRadius.full,
                      ),
                      child: Text(
                        _providerLabel,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: Colors.white.withValues(alpha: 0.92),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          HFIconButton(
            onPressed: onEdit,
            icon: Icons.edit_outlined,
            color: Colors.white,
            backgroundColor: Colors.white.withValues(alpha: 0.18),
            size: 38,
            iconSize: 18,
            tooltip: 'Đổi tên hiển thị',
          ),
        ],
      ),
    );
  }

  void _changeAvatar(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(
                    'Đổi ảnh đại diện',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.textPrimaryOf(sheetContext),
                    ),
                  ),
                ),
                ListTile(
                  leading: CircleAvatar(
                    backgroundColor: AppTheme.tintOf(
                      sheetContext,
                      AppTheme.lightBlue,
                      AppTheme.blue,
                    ),
                    child: const Icon(
                      Icons.photo_library_rounded,
                      color: AppTheme.blue,
                    ),
                  ),
                  title: const Text('Chọn từ thư viện ảnh'),
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    _pickAvatarFromGallery(context);
                  },
                ),
                ListTile(
                  leading: CircleAvatar(
                    backgroundColor: AppTheme.tintOf(
                      sheetContext,
                      AppTheme.lightGreen,
                      AppTheme.primary,
                    ),
                    child: const Icon(
                      Icons.camera_alt_rounded,
                      color: AppTheme.primary,
                    ),
                  ),
                  title: const Text('Chụp ảnh mới'),
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    _pickAvatarFromCamera(context);
                  },
                ),
                if (user.avatarPath != null || user.avatarBase64 != null)
                  ListTile(
                    leading: CircleAvatar(
                      backgroundColor: AppTheme.tintOf(
                        sheetContext,
                        AppTheme.lightPink,
                        AppTheme.danger,
                      ),
                      child: const Icon(
                        Icons.delete_outline_rounded,
                        color: AppTheme.danger,
                      ),
                    ),
                    title: const Text('Xóa ảnh đại diện'),
                    onTap: () {
                      Navigator.of(sheetContext).pop();
                      _removeAvatar(context);
                    },
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<String?> _encodeAvatarBase64(String filePath) async {
    try {
      final bytes = await File(filePath).readAsBytes();
      if (bytes.length > 220 * 1024) return null;
      return base64Encode(bytes);
    } catch (_) {
      return null;
    }
  }

  Future<void> _pickAvatarFromGallery(BuildContext context) async {
    final allowed = await PermissionPromptService.ensureExplained(
      context,
      AppPermissionKind.photos,
    );
    if (!allowed || !context.mounted) return;

    final auth = AuthScope.of(context, listen: false);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final picker = ImagePicker();
      final pickedFile = await picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 256,
        maxHeight: 256,
        imageQuality: 70,
      );
      if (pickedFile != null) {
        final b64 = await _encodeAvatarBase64(pickedFile.path);
        await auth.updateProfile(
          avatarPath: pickedFile.path,
          avatarBase64: b64,
        );
        messenger.showSnackBar(
          const SnackBar(content: Text('Đã cập nhật ảnh đại diện.')),
        );
      }
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text(
            'Không thể truy cập thư viện ảnh. Vui lòng kiểm tra quyền trong cài đặt thiết bị.',
          ),
        ),
      );
    }
  }

  Future<void> _pickAvatarFromCamera(BuildContext context) async {
    final allowed = await PermissionPromptService.ensureExplained(
      context,
      AppPermissionKind.camera,
    );
    if (!allowed || !context.mounted) return;

    final auth = AuthScope.of(context, listen: false);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final picker = ImagePicker();
      final pickedFile = await picker.pickImage(
        source: ImageSource.camera,
        maxWidth: 256,
        maxHeight: 256,
        imageQuality: 70,
      );
      if (pickedFile != null) {
        final b64 = await _encodeAvatarBase64(pickedFile.path);
        await auth.updateProfile(
          avatarPath: pickedFile.path,
          avatarBase64: b64,
        );
        messenger.showSnackBar(
          const SnackBar(content: Text('Đã cập nhật ảnh đại diện.')),
        );
      }
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text(
            'Không thể mở máy ảnh. Vui lòng kiểm tra quyền trong cài đặt thiết bị.',
          ),
        ),
      );
    }
  }

  void _removeAvatar(BuildContext context) {
    final auth = AuthScope.of(context, listen: false);
    final messenger = ScaffoldMessenger.of(context);
    auth.updateProfile(avatarPath: '', avatarBase64: '').then((_) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Đã xóa ảnh đại diện.')),
      );
    });
  }
}

class _ThemeModeTile extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: ThemeService.instance,
      builder: (context, _) {
        final theme = ThemeService.instance;
        return SettingsTile(
          icon: Icons.dark_mode_outlined,
          title: 'Chế độ giao diện',
          subtitle: theme.label,
          iconColor: AppTheme.purple,
          onTap: () => _pickTheme(context),
        );
      },
    );
  }

  Future<void> _pickTheme(BuildContext context) async {
    final current = ThemeService.instance.mode;
    final picked = await showModalBottomSheet<ThemeMode>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                child: Text(
                  'Chọn chế độ giao diện',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.textPrimaryOf(sheetContext),
                  ),
                ),
              ),
              for (final entry in const [
                (ThemeMode.light, 'Giao diện Sáng', Icons.light_mode_rounded),
                (
                  ThemeMode.dark,
                  'Giao diện Tối (Dark Mode)',
                  Icons.dark_mode_rounded,
                ),
                (
                  ThemeMode.system,
                  'Theo cài đặt hệ thống',
                  Icons.brightness_auto_rounded,
                ),
              ])
                RadioListTile<ThemeMode>(
                  value: entry.$1,
                  groupValue: current,
                  activeColor: AppTheme.primary,
                  secondary: Icon(entry.$3),
                  title: Text(entry.$2),
                  onChanged: (v) => Navigator.of(sheetContext).pop(v),
                ),
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );
    if (picked != null) {
      await ThemeService.instance.setMode(picked);
    }
  }
}

class _SoundSwitchTile extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AudioService(),
      builder: (context, _) {
        final isEnabled = AudioService().soundEnabled;
        return SettingsTile(
          icon: Icons.volume_up_outlined,
          title: 'Âm thanh ứng dụng',
          subtitle: isEnabled
              ? 'Đã bật hiệu ứng âm thanh'
              : 'Đã tắt hiệu ứng âm thanh',
          iconColor: AppTheme.blue,
          showChevron: false,
          trailing: Switch(
            value: isEnabled,
            activeColor: AppTheme.primary,
            onChanged: (val) {
              AudioService().setSoundEnabled(val);
              if (val) AudioService().playDing();
            },
          ),
          onTap: () {
            final newVal = !isEnabled;
            AudioService().setSoundEnabled(newVal);
            if (newVal) AudioService().playDing();
          },
        );
      },
    );
  }
}

class _NotificationSwitchTile extends StatefulWidget {
  @override
  State<_NotificationSwitchTile> createState() =>
      _NotificationSwitchTileState();
}

class _NotificationSwitchTileState extends State<_NotificationSwitchTile> {
  bool _value = false;
  bool _isRequesting = false;

  @override
  void initState() {
    super.initState();
    _loadSavedState();
  }

  Future<void> _loadSavedState() async {
    final saved = await AppSettingsStore.instance
        .getBool(AppSettingsStore.keyNotificationsEnabled);
    if (mounted && saved != null) {
      setState(() => _value = saved);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SettingsTile(
      icon: Icons.notifications_active_outlined,
      title: 'Cho phép thông báo',
      subtitle:
          _value ? 'Đã bật thông báo' : 'Nhắc nhở lịch tập và uống nước',
      iconColor: AppTheme.orange,
      showChevron: false,
      trailing: _isRequesting
          ? const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : Switch(
              value: _value,
              activeColor: AppTheme.primary,
              onChanged: _toggleNotification,
            ),
      onTap: () => _toggleNotification(!_value),
    );
  }

  Future<void> _toggleNotification(bool enable) async {
    if (_isRequesting) return;

    if (enable) {
      final allowed = await PermissionPromptService.ensureExplained(
        context,
        AppPermissionKind.notifications,
      );
      if (!allowed || !mounted) return;

      final messenger = ScaffoldMessenger.of(context);
      setState(() => _isRequesting = true);

      final service = NotificationService();
      await service.init();
      final granted = await service.requestPermission();

      if (granted && mounted) {
        await AppSettingsStore.instance
            .setBool(AppSettingsStore.keyNotificationsEnabled, true);
        setState(() {
          _value = true;
          _isRequesting = false;
        });

        await service.showNotification(
          id: 0,
          title: 'HealthFlow xin chào!',
          body: 'Bạn đã sẵn sàng nhận thông báo nhắc nhở sức khỏe.',
        );
      } else {
        if (mounted) {
          setState(() {
            _value = false;
            _isRequesting = false;
          });
          messenger.showSnackBar(
            const SnackBar(
              content: Text(
                'Vui lòng cấp quyền thông báo trong cài đặt hệ thống để tiếp tục.',
              ),
            ),
          );
        }
      }
    } else {
      final messenger = ScaffoldMessenger.of(context);
      await AppSettingsStore.instance
          .setBool(AppSettingsStore.keyNotificationsEnabled, false);
      if (!mounted) return;
      setState(() => _value = false);
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Đã tắt thông báo. Bạn có thể bật lại bất cứ lúc nào.'),
        ),
      );
    }
  }
}

class _SectionLabel extends StatelessWidget {
  final String text;

  const _SectionLabel(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 10),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.bold,
          color: AppTheme.textSecondaryOf(context),
        ),
      ),
    );
  }
}

class _PasswordField extends StatefulWidget {
  final TextEditingController controller;
  final String label;

  const _PasswordField({required this.controller, required this.label});

  @override
  State<_PasswordField> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<_PasswordField> {
  bool _obscure = true;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: widget.controller,
      obscureText: _obscure,
      decoration: InputDecoration(
        labelText: widget.label,
        prefixIcon: const Icon(Icons.lock_outline_rounded, size: 20),
        suffixIcon: IconButton(
          onPressed: () => setState(() => _obscure = !_obscure),
          icon: Icon(
            _obscure
                ? Icons.visibility_off_outlined
                : Icons.visibility_outlined,
            size: 20,
          ),
        ),
      ),
    );
  }
}
