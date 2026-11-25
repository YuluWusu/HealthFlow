import 'package:flutter/material.dart';

import '../data/auth_repository.dart';
import '../data/auth_scope.dart';
import '../models/user.dart';
import '../services/firebase_bootstrap.dart';
import '../theme/app_theme.dart';
import '../widgets/app_buttons.dart';
import '../widgets/app_card.dart';
import '../widgets/app_text_field.dart';
import '../widgets/error_banner.dart';

/// Màn hình Quên mật khẩu chuyên biệt gồm 2 bước rõ ràng:
/// 1. Xác minh địa chỉ Email/Gmail đã đăng ký tài khoản thật trên hệ thống.
/// 2. Sau khi xác minh đúng tài khoản, cho phép đặt lại mật khẩu mới ngay tại chỗ
///    (kèm tùy chọn gửi đường dẫn khôi phục về hộp thư Gmail nếu muốn).
class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({
    super.key,
    this.initialEmail = '',
  });

  final String initialEmail;

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _emailFormKey = GlobalKey<FormState>();
  final _passwordFormKey = GlobalKey<FormState>();

  late final TextEditingController _emailController =
      TextEditingController(text: widget.initialEmail);
  final _newPasswordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  User? _verifiedUser;
  bool _isBusy = false;
  String? _errorMessage;
  String? _infoMessage;

  @override
  void dispose() {
    _emailController.dispose();
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _verifyEmail() async {
    if (_isBusy) return;
    if (!(_emailFormKey.currentState?.validate() ?? false)) return;

    setState(() {
      _isBusy = true;
      _errorMessage = null;
      _infoMessage = null;
    });

    final auth = AuthScope.of(context, listen: false);
    try {
      final found = await auth.verifyRegisteredEmail(_emailController.text);
      if (!mounted) return;
      setState(() {
        _verifiedUser = found;
        _isBusy = false;
      });
    } on AuthException catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.message;
        _isBusy = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Không thể kiểm tra tài khoản lúc này. Vui lòng thử lại.';
        _isBusy = false;
      });
    }
  }

  Future<void> _submitNewPassword() async {
    if (_isBusy || _verifiedUser == null) return;
    if (!(_passwordFormKey.currentState?.validate() ?? false)) return;

    setState(() {
      _isBusy = true;
      _errorMessage = null;
      _infoMessage = null;
    });

    final auth = AuthScope.of(context, listen: false);
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);

    try {
      await auth.resetPasswordForVerifiedEmail(
        email: _verifiedUser!.email,
        newPassword: _newPasswordController.text,
        confirmPassword: _confirmPasswordController.text,
      );
      if (!mounted) return;
      messenger.showSnackBar(
        const SnackBar(
          content: Text(
            'Đã đổi mật khẩu mới thành công! Vui lòng đăng nhập lại.',
          ),
        ),
      );
      navigator.pop(_verifiedUser!.email);
    } on AuthException catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.message;
        _isBusy = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Không thể cập nhật mật khẩu lúc này.';
        _isBusy = false;
      });
    }
  }

  Future<void> _sendResetLinkViaGmail() async {
    if (_isBusy) return;
    final mail = (_verifiedUser?.email ?? _emailController.text).trim();
    if (!AuthRepository.isValidEmail(mail)) {
      setState(() => _errorMessage = 'Vui lòng nhập đúng địa chỉ email trước.');
      return;
    }

    setState(() {
      _isBusy = true;
      _errorMessage = null;
      _infoMessage = null;
    });

    final auth = AuthScope.of(context, listen: false);
    try {
      final msg = await auth.sendPasswordResetLink(mail);
      if (!mounted) return;
      setState(() {
        _infoMessage = msg;
        _isBusy = false;
      });
    } on AuthException catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.message;
        _isBusy = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return LeaderThemeScope(
      child: Builder(
        builder: (context) => _buildContent(context),
      ),
    );
  }

  Widget _buildContent(BuildContext context) {
    final textPrimary = AppTheme.textPrimaryOf(context);
    final textSecondary = AppTheme.textSecondaryOf(context);
    final verified = _verifiedUser;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          onPressed: () => Navigator.of(context).maybePop(),
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          tooltip: 'Quay lại',
        ),
        title: const Text('Khôi phục mật khẩu'),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Thanh tiến trình 2 bước
              Row(
                children: [
                  _StepPill(
                    number: '1',
                    label: 'Xác minh email',
                    active: true,
                    done: verified != null,
                  ),
                  Expanded(
                    child: Container(
                      height: 2,
                      margin: const EdgeInsets.symmetric(horizontal: 8),
                      color: verified != null
                          ? AppTheme.primary
                          : textSecondary.withValues(alpha: 0.25),
                    ),
                  ),
                  _StepPill(
                    number: '2',
                    label: 'Đặt mật khẩu mới',
                    active: verified != null,
                    done: false,
                  ),
                ],
              ),
              const SizedBox(height: 24),
              Center(
                child: Container(
                  width: 68,
                  height: 68,
                  decoration: BoxDecoration(
                    color: AppTheme.primary.withValues(alpha: 0.14),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    verified == null
                        ? Icons.mark_email_read_outlined
                        : Icons.lock_reset_rounded,
                    size: 34,
                    color: AppTheme.primary,
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Text(
                verified == null
                    ? 'Kiểm tra tài khoản đã đăng ký'
                    : 'Tạo mật khẩu mới',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                verified == null
                    ? 'Nhập đúng địa chỉ Gmail hoặc Email bạn đã dùng để đăng ký HealthFlow.'
                    : 'Tài khoản hợp lệ! Hãy nhập mật khẩu mới để sử dụng cho lần đăng nhập tiếp theo.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13.5,
                  height: 1.45,
                  color: textSecondary,
                ),
              ),
              const SizedBox(height: 26),

              if (verified == null)
                Form(
                  key: _emailFormKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      AppTextField(
                        label: 'Email đăng ký',
                        hint: 'vidu@gmail.com',
                        icon: Icons.mail_outline_rounded,
                        controller: _emailController,
                        keyboardType: TextInputType.emailAddress,
                        textInputAction: TextInputAction.done,
                        enabled: !_isBusy,
                        onChanged: (_) {
                          if (_errorMessage != null) {
                            setState(() => _errorMessage = null);
                          }
                        },
                        onFieldSubmitted: (_) => _verifyEmail(),
                        validator: (val) {
                          final v = val?.trim() ?? '';
                          if (v.isEmpty) return 'Vui lòng nhập email.';
                          if (!AuthRepository.isValidEmail(v)) {
                            return 'Email không đúng định dạng.';
                          }
                          return null;
                        },
                      ),
                      if (_errorMessage != null) ...[
                        const SizedBox(height: 14),
                        ErrorBanner(message: _errorMessage!),
                      ],
                      if (_infoMessage != null) ...[
                        const SizedBox(height: 14),
                        _SuccessBanner(message: _infoMessage!),
                      ],
                      const SizedBox(height: 22),
                      PrimaryButton(
                        label: 'Xác minh tài khoản',
                        icon: Icons.verified_user_outlined,
                        isLoading: _isBusy,
                        onPressed: _verifyEmail,
                      ),
                    ],
                  ),
                )
              else
                Form(
                  key: _passwordFormKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      AppCard(
                        padding: const EdgeInsets.all(14),
                        child: Row(
                          children: [
                            CircleAvatar(
                              radius: 22,
                              backgroundColor:
                                  AppTheme.primary.withValues(alpha: 0.15),
                              child: Text(
                                verified.initial,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: AppTheme.primary,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    verified.effectiveDisplayName,
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.bold,
                                      color: textPrimary,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    verified.email,
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      color: textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            TextButton(
                              onPressed: _isBusy
                                  ? null
                                  : () => setState(() {
                                        _verifiedUser = null;
                                        _newPasswordController.clear();
                                        _confirmPasswordController.clear();
                                        _errorMessage = null;
                                        _infoMessage = null;
                                      }),
                              child: const Text('Đổi email'),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 18),
                      AppTextField(
                        label: 'Mật khẩu mới',
                        hint: 'Ít nhất 6 ký tự',
                        icon: Icons.lock_outline_rounded,
                        controller: _newPasswordController,
                        isPassword: true,
                        enabled: !_isBusy,
                        onChanged: (_) {
                          if (_errorMessage != null) {
                            setState(() => _errorMessage = null);
                          }
                        },
                        validator: (val) {
                          final v = val ?? '';
                          if (v.isEmpty) return 'Vui lòng nhập mật khẩu mới.';
                          if (v.length < 6) {
                            return 'Mật khẩu mới cần ít nhất 6 ký tự.';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 16),
                      AppTextField(
                        label: 'Nhập lại mật khẩu mới',
                        hint: 'Nhập khớp mật khẩu ở trên',
                        icon: Icons.lock_reset_rounded,
                        controller: _confirmPasswordController,
                        isPassword: true,
                        textInputAction: TextInputAction.done,
                        enabled: !_isBusy,
                        onFieldSubmitted: (_) => _submitNewPassword(),
                        validator: (val) {
                          if ((val ?? '').isEmpty) {
                            return 'Vui lòng nhập lại mật khẩu mới.';
                          }
                          if (val != _newPasswordController.text) {
                            return 'Mật khẩu nhập lại không khớp.';
                          }
                          return null;
                        },
                      ),
                      if (_errorMessage != null) ...[
                        const SizedBox(height: 14),
                        ErrorBanner(message: _errorMessage!),
                      ],
                      if (_infoMessage != null) ...[
                        const SizedBox(height: 14),
                        _SuccessBanner(message: _infoMessage!),
                      ],
                      const SizedBox(height: 22),
                      PrimaryButton(
                        label: 'Lưu mật khẩu mới',
                        icon: Icons.check_circle_outline_rounded,
                        isLoading: _isBusy,
                        onPressed: _submitNewPassword,
                      ),
                    ],
                  ),
                ),

              if (FirebaseBootstrap.isAvailable) ...[
                const SizedBox(height: 16),
                Center(
                  child: TextButton.icon(
                    onPressed: _isBusy ? null : _sendResetLinkViaGmail,
                    icon: const Icon(Icons.forward_to_inbox_rounded, size: 18),
                    label: const Text(
                      'Hoặc gửi liên kết đặt lại qua hộp thư Gmail',
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _StepPill extends StatelessWidget {
  const _StepPill({
    required this.number,
    required this.label,
    required this.active,
    required this.done,
  });

  final String number;
  final String label;
  final bool active;
  final bool done;

  @override
  Widget build(BuildContext context) {
    final color = active ? AppTheme.primary : AppTheme.textSecondaryOf(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 24,
          height: 24,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: active
                ? AppTheme.primary
                : AppTheme.textSecondaryOf(context).withValues(alpha: 0.18),
            shape: BoxShape.circle,
          ),
          child: done
              ? const Icon(Icons.check_rounded, size: 15, color: Colors.white)
              : Text(
                  number,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: active ? Colors.white : color,
                  ),
                ),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: active ? FontWeight.w700 : FontWeight.w500,
            color: active ? AppTheme.textPrimaryOf(context) : color,
          ),
        ),
      ],
    );
  }
}

class _SuccessBanner extends StatelessWidget {
  const _SuccessBanner({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppTheme.primary.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.primary.withValues(alpha: 0.3)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.check_circle_outline_rounded,
            size: 19,
            color: AppTheme.primary,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                fontSize: 12.5,
                height: 1.4,
                color: AppTheme.textPrimaryOf(context),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
