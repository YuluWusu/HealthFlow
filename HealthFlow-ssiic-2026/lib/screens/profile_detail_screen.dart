// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import '../data/auth_scope.dart';
import '../models/user.dart';
import '../theme/app_theme.dart';
import '../widgets/adaptive_layout.dart';
import '../widgets/app_card.dart';
import '../widgets/user_avatar.dart';

/// Màn hình Thông tin cá nhân:
/// - Tách riêng **Tên hiển thị** (biệt danh chào hỏi) và **Họ và tên đầy đủ**.
/// - Sử dụng **Ngày tháng năm sinh** (tự động tính tuổi chính xác).
class ProfileDetailScreen extends StatefulWidget {
  const ProfileDetailScreen({super.key});

  @override
  State<ProfileDetailScreen> createState() => _ProfileDetailScreenState();
}

class _ProfileDetailScreenState extends State<ProfileDetailScreen> {
  bool _isEditing = false;

  late final TextEditingController _displayNameController;
  late final TextEditingController _fullNameController;
  late final TextEditingController _emailController;

  late String _originalDisplayName;
  late String _originalFullName;
  DateTime? _selectedBirthDate;
  DateTime? _originalBirthDate;
  late String _selectedGender;
  late String _originalGender;
  late String _selectedActivity;
  late String _originalActivity;

  @override
  void initState() {
    super.initState();
    _displayNameController = TextEditingController();
    _fullNameController = TextEditingController();
    _emailController = TextEditingController();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_isEditing) {
      final user = AuthScope.of(context).currentUser;
      _originalDisplayName = user?.effectiveDisplayName ?? '';
      _originalFullName = user?.fullName ?? '';
      _displayNameController.text = _originalDisplayName;
      _fullNameController.text = _originalFullName;
      _emailController.text = user?.email ?? '';

      final fallbackYear = DateTime.now().year - (user?.age ?? 25);
      _originalBirthDate = user?.birthDate ?? DateTime(fallbackYear, 1, 1);
      _selectedBirthDate = _originalBirthDate;

      _originalGender = user?.gender ?? 'male';
      _selectedGender = _originalGender;
      _originalActivity = user?.activityLevel ?? 'light';
      _selectedActivity = _originalActivity;
    }
  }

  @override
  void dispose() {
    _displayNameController.dispose();
    _fullNameController.dispose();
    _emailController.dispose();
    super.dispose();
  }

  int _computeAge(DateTime? dob) {
    if (dob == null) return 25;
    final now = DateTime.now();
    var years = now.year - dob.year;
    if (now.month < dob.month ||
        (now.month == dob.month && now.day < dob.day)) {
      years--;
    }
    return years.clamp(1, 120);
  }

  String _formatDate(DateTime? dob) {
    if (dob == null) return 'Chưa chọn';
    final d = dob.day.toString().padLeft(2, '0');
    final m = dob.month.toString().padLeft(2, '0');
    return '$d/$m/${dob.year}';
  }

  Future<void> _pickBirthDate() async {
    if (!_isEditing) return;
    final now = DateTime.now();
    final initial = _selectedBirthDate ?? DateTime(now.year - 25, 1, 1);
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(now.year - 105, 1, 1),
      lastDate: DateTime(now.year - 6, 12, 31),
      helpText: 'Chọn ngày tháng năm sinh',
      cancelText: 'Hủy',
      confirmText: 'Chọn',
    );
    if (picked != null && mounted) {
      setState(() => _selectedBirthDate = picked);
    }
  }

  Future<void> _save() async {
    final displayName = _displayNameController.text.trim();
    final fullName = _fullNameController.text.trim();

    if (displayName.isEmpty) {
      _showMessage('Tên hiển thị không được để trống.');
      return;
    }
    if (fullName.isEmpty || fullName.length < 2) {
      _showMessage('Họ và tên đầy đủ phải có ít nhất 2 ký tự.');
      return;
    }

    final dob = _selectedBirthDate;
    final computedAge = _computeAge(dob);
    final auth = AuthScope.of(context, listen: false);
    await auth.updateProfile(
      displayName: displayName,
      fullName: fullName,
      birthDate: dob,
      age: computedAge,
      gender: _selectedGender,
      activityLevel: _selectedActivity,
    );
    if (!mounted) return;
    setState(() {
      _isEditing = false;
      _originalDisplayName = displayName;
      _originalFullName = fullName;
      _originalBirthDate = dob;
      _originalGender = _selectedGender;
      _originalActivity = _selectedActivity;
    });
    _showMessage('Đã cập nhật thông tin cá nhân.');
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  bool get _hasUnsavedChanges =>
      _isEditing &&
      (_displayNameController.text.trim() != _originalDisplayName ||
          _fullNameController.text.trim() != _originalFullName ||
          _selectedBirthDate != _originalBirthDate ||
          _selectedGender != _originalGender ||
          _selectedActivity != _originalActivity);

  @override
  Widget build(BuildContext context) {
    return LeaderThemeScope(
      child: Builder(
        builder: (context) => _buildContent(context),
      ),
    );
  }

  Widget _buildContent(BuildContext context) {
    final user = AuthScope.of(context).currentUser;
    if (user == null) return const SizedBox.shrink();

    final textPrimary = AppTheme.textPrimaryOf(context);
    final textSecondary = AppTheme.textSecondaryOf(context);
    final age = _computeAge(_selectedBirthDate);

    return PopScope(
      canPop: !_isEditing,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;

        if (_hasUnsavedChanges) {
          final confirm = await showDialog<bool>(
            context: context,
            builder: (dialogContext) => AlertDialog(
              title: const Text('Chưa lưu thay đổi'),
              content: const Text(
                'Bạn có những thay đổi chưa được lưu. Bạn có chắc chắn muốn thoát?',
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(false),
                  child: const Text('Ở lại'),
                ),
                ElevatedButton(
                  onPressed: () => Navigator.of(dialogContext).pop(true),
                  child: const Text('Thoát'),
                ),
              ],
            ),
          );
          if (confirm == true) {
            setState(() {
              _isEditing = false;
              _displayNameController.text = _originalDisplayName;
              _fullNameController.text = _originalFullName;
              _selectedBirthDate = _originalBirthDate;
              _selectedGender = _originalGender;
              _selectedActivity = _originalActivity;
            });
            if (context.mounted) Navigator.of(context).pop();
          }
        } else {
          setState(() => _isEditing = false);
          if (context.mounted) Navigator.of(context).pop();
        }
      },
      child: Scaffold(
        appBar: AdaptiveLayout.isLandscape(context)
            ? null
            : AppBar(
                title: const Text(
                  'Thông tin cá nhân',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                leading: IconButton(
                  icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
                  onPressed: () => Navigator.of(context).maybePop(),
                ),
              ),
        body: Builder(
          builder: (context) {
            final isLandscape = AdaptiveLayout.isLandscape(context);

            final avatarBlock = Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Center(
                  child: Container(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: AppTheme.primary, width: 3),
                    ),
                    child: CircleAvatar(
                      radius: 48,
                      backgroundImage:
                          resolveUserAvatarImage(user, resizeWidth: 220),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Center(
                  child: Text(
                    user.effectiveDisplayName,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: textPrimary,
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Center(
                  child: Text(
                    user.email,
                    style: TextStyle(
                      fontSize: 12.5,
                      color: textSecondary,
                    ),
                  ),
                ),
              ],
            );

            final actionButtons = _isEditing
                ? Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () {
                            setState(() {
                              _isEditing = false;
                              _displayNameController.text =
                                  _originalDisplayName;
                              _fullNameController.text = _originalFullName;
                              _selectedBirthDate = _originalBirthDate;
                              _selectedGender = _originalGender;
                              _selectedActivity = _originalActivity;
                            });
                          },
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          child: const Text('Hủy'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: ElevatedButton(
                          onPressed: _save,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppTheme.primary,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          child: const Text('Lưu thay đổi'),
                        ),
                      ),
                    ],
                  )
                : SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: () => setState(() => _isEditing = true),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.primary,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: const Text('Chỉnh sửa thông tin'),
                    ),
                  );

            final formCard = AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    controller: _displayNameController,
                    enabled: _isEditing,
                    decoration: const InputDecoration(
                      labelText: 'Tên hiển thị (dùng để chào hỏi)',
                      helperText: 'Hiển thị ở Trang chủ và Cài đặt',
                      prefixIcon: Icon(
                        Icons.face_retouching_natural_rounded,
                        size: 20,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: _fullNameController,
                    enabled: _isEditing,
                    decoration: const InputDecoration(
                      labelText: 'Họ và tên đầy đủ',
                      helperText: 'Dùng trên hồ sơ cá nhân & báo cáo sức khỏe',
                      prefixIcon: Icon(Icons.badge_outlined, size: 20),
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: _emailController,
                    enabled: false,
                    decoration: const InputDecoration(
                      labelText: 'Email đăng nhập',
                      prefixIcon: Icon(Icons.mail_outline_rounded, size: 20),
                    ),
                  ),
                  const SizedBox(height: 16),
                  InkWell(
                    onTap: _isEditing ? _pickBirthDate : null,
                    borderRadius: BorderRadius.circular(14),
                    child: InputDecorator(
                      decoration: InputDecoration(
                        labelText: 'Ngày tháng năm sinh',
                        enabled: _isEditing,
                        prefixIcon: const Icon(Icons.cake_outlined, size: 20),
                        suffixIcon: _isEditing
                            ? const Icon(
                                Icons.calendar_month_rounded,
                                color: AppTheme.primary,
                                size: 20,
                              )
                            : null,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              _formatDate(_selectedBirthDate),
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                color: _isEditing ? textPrimary : textSecondary,
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: AppTheme.tintOf(
                                context,
                                AppTheme.lightGreen,
                                AppTheme.primary,
                              ),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              '$age tuổi',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: AppTheme.primary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  DropdownButtonFormField<String>(
                    value: _selectedGender,
                    decoration: const InputDecoration(
                      labelText: 'Giới tính',
                      prefixIcon: Icon(Icons.wc_rounded, size: 20),
                    ),
                    items: const [
                      DropdownMenuItem(value: 'male', child: Text('Nam')),
                      DropdownMenuItem(value: 'female', child: Text('Nữ')),
                    ],
                    onChanged: _isEditing
                        ? (value) {
                            if (value != null) {
                              setState(() => _selectedGender = value);
                            }
                          }
                        : null,
                  ),
                  const SizedBox(height: 16),
                  DropdownButtonFormField<String>(
                    value: _selectedActivity,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Mức độ vận động',
                      prefixIcon: Icon(Icons.directions_run_rounded, size: 20),
                    ),
                    items: ActivityLevel.values
                        .map(
                          (lv) => DropdownMenuItem(
                            value: lv.storeName,
                            child: Text(
                              '${lv.label} (${lv.subtitle})',
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 13),
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: _isEditing
                        ? (value) {
                            if (value != null) {
                              setState(() => _selectedActivity = value);
                            }
                          }
                        : null,
                  ),
                ],
              ),
            );

            if (isLandscape) {
              return SafeArea(
                child: AdaptiveTwoPane(
                  leftFlex: 4,
                  rightFlex: 7,
                  centerLeftVertically: false,
                  left: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const InlineLandscapeHeader(title: 'Thông tin cá nhân'),
                      const SizedBox(height: 6),
                      avatarBlock,
                      const SizedBox(height: 18),
                      actionButtons,
                    ],
                  ),
                  right: formCard,
                ),
              );
            }

            return ListView(
              padding: const EdgeInsets.all(20),
              children: [
                avatarBlock,
                const SizedBox(height: 20),
                formCard,
                const SizedBox(height: 24),
                actionButtons,
              ],
            );
          },
        ),
      ),
    );
  }
}
