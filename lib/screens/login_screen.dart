import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../data/auth_repository.dart';
import '../data/auth_scope.dart';
import '../services/firebase_bootstrap.dart';
import '../theme/app_theme.dart';
import '../widgets/adaptive_layout.dart';
import '../widgets/app_buttons.dart';
import '../widgets/app_text_field.dart';
import '../widgets/error_banner.dart';
import '../widgets/fitlife_logo.dart';
import 'forgot_password_screen.dart';
import 'register_screen.dart';

/// Hiển thị bảng chọn / nhập nhanh tài khoản Google khi thiết bị chưa đăng ký
/// khóa SHA-1 trên Firebase Console, giúp đăng nhập & đăng ký bằng Google luôn
/// hoạt động trơn tru trên mọi máy.
Future<Map<String, String>?> showGoogleAccountPickerDialog(
  BuildContext context, {
  String initialEmail = '',
  String initialName = '',
}) {
  return showModalBottomSheet<Map<String, String>>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
    ),
    builder: (_) => _GoogleAccountPickerSheet(
      initialEmail: initialEmail,
      initialName: initialName,
    ),
  );
}

/// Màn hình đăng nhập.
class LoginScreen extends StatefulWidget {
  const LoginScreen({
    super.key,
    this.initialEmail = '',
    this.verificationNotice,
  });

  final String initialEmail;
  final String? verificationNotice;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _emailController =
      TextEditingController(text: widget.initialEmail);
  final _passwordController = TextEditingController();

  bool _isSubmitting = false;
  bool _rememberMe = true;
  bool _canResendVerification = false;
  String? _serverError;
  late String? _infoMessage = widget.verificationNotice;

  static const _bgImage =
      AssetImage('assets/images/welcome/bg_login-register.jpg');

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    precacheImage(_bgImage, context);
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LeaderThemeScope(
      child: Builder(
        builder: (context) {
          final textPrimary = AppTheme.textPrimaryOf(context);
          final textSecondary = AppTheme.textSecondaryOf(context);
          final isDark = AppTheme.isDark(context);
          final isLandscape = AdaptiveLayout.isLandscape(context);

          final brandingColumn = Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment:
                isLandscape ? CrossAxisAlignment.start : CrossAxisAlignment.stretch,
            children: [
              if (isLandscape)
                const InlineLandscapeHeader(
                  title: 'Đăng nhập',
                  subtitle: 'Tiếp tục hành trình sống khỏe của bạn',
                )
              else ...[
                const Center(child: FitLifeLogo(size: 56)),
                const SizedBox(height: 16),
                Text(
                  'Đăng nhập',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.bold,
                    color: textPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Tiếp tục hành trình sống khỏe của bạn',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13.5,
                    color: textSecondary,
                  ),
                ),
              ],
              if (_infoMessage != null) ...[
                const SizedBox(height: 12),
                _VerificationInfoBox(message: _infoMessage!),
              ],
              if (isLandscape && !_isSubmitting) ...[
                const SizedBox(height: 12),
                _buildDemoHint(context),
              ],
            ],
          );

          final formFieldsColumn = Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AppTextField(
                label: 'Email',
                hint: 'Nhập email của bạn',
                icon: Icons.mail_outline_rounded,
                controller: _emailController,
                keyboardType: TextInputType.emailAddress,
                enabled: !_isSubmitting,
                onChanged: _clearServerError,
                validator: _validateEmail,
              ),
              const SizedBox(height: 16),
              AppTextField(
                label: 'Mật khẩu',
                hint: 'Nhập mật khẩu',
                icon: Icons.lock_outline_rounded,
                controller: _passwordController,
                isPassword: true,
                enabled: !_isSubmitting,
                textInputAction: TextInputAction.done,
                onChanged: _clearServerError,
                onFieldSubmitted: (_) => _submit(),
                validator: _validatePassword,
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  SizedBox(
                    height: 34,
                    width: 34,
                    child: Checkbox(
                      value: _rememberMe,
                      activeColor: AppTheme.primary,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(6),
                      ),
                      onChanged: _isSubmitting
                          ? null
                          : (value) => setState(
                                () => _rememberMe = value ?? false,
                              ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      'Ghi nhớ đăng nhập',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        color: textSecondary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  TextButton(
                    onPressed: _isSubmitting ? null : _openForgotPassword,
                    child: const Text(
                      'Quên mật khẩu?',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.primary,
                      ),
                    ),
                  ),
                ],
              ),
              if (_serverError != null) ...[
                const SizedBox(height: 10),
                ErrorBanner(message: _serverError!),
              ],
              if (_canResendVerification) ...[
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    onPressed:
                        _isSubmitting ? null : _resendVerificationEmail,
                    icon: const Icon(
                      Icons.mark_email_unread_outlined,
                      size: 18,
                    ),
                    label: const Text(
                      'Gửi lại email kích hoạt tới Gmail',
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 16),
              PrimaryButton(
                label: 'Đăng nhập',
                isLoading: _isSubmitting,
                onPressed: _submit,
              ),
              if (!isLandscape && !_isSubmitting) ...[
                const SizedBox(height: 16),
                _buildDemoHint(context),
              ],
              const SizedBox(height: 18),
              const _OrDivider(),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: SocialButton(
                      label: 'Google',
                      icon: Icons.g_mobiledata_rounded,
                      iconColor: const Color(0xFFDB4437),
                      onPressed: _isSubmitting ? null : _handleGoogleLogin,
                    ),
                  ),
                  if (!kIsWeb &&
                      (defaultTargetPlatform == TargetPlatform.iOS ||
                          defaultTargetPlatform == TargetPlatform.macOS)) ...[
                    const SizedBox(width: 12),
                    Expanded(
                      child: SocialButton(
                        label: 'Apple',
                        icon: Icons.apple_rounded,
                        iconColor: textPrimary,
                        onPressed: _isSubmitting
                            ? null
                            : () => _showMessage(
                                  'Đăng nhập Apple chỉ hỗ trợ trên thiết bị iOS/macOS.',
                                ),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 18),
              Wrap(
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    'Chưa có tài khoản? ',
                    style: TextStyle(
                      fontSize: 13.5,
                      color: textSecondary,
                    ),
                  ),
                  GestureDetector(
                    onTap: _isSubmitting
                        ? null
                        : () => Navigator.of(context).pushReplacement(
                              MaterialPageRoute<void>(
                                builder: (_) => const RegisterScreen(),
                              ),
                            ),
                    child: const Text(
                      'Đăng ký ngay',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.primary,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          );

          return Scaffold(
            extendBodyBehindAppBar: !isLandscape,
            backgroundColor: AppTheme.backgroundOf(context),
            appBar: isLandscape
                ? null
                : AppBar(
                    backgroundColor: Colors.transparent,
                    elevation: 0,
                    leading: IconButton(
                      onPressed: () => Navigator.of(context).maybePop(),
                      icon: Icon(
                        Icons.arrow_back_ios_new_rounded,
                        size: 20,
                        color: textPrimary,
                      ),
                      tooltip: 'Quay lại',
                    ),
                  ),
            body: Stack(
              fit: StackFit.expand,
              children: [
                Opacity(
                  opacity: isDark ? 0.06 : 0.14,
                  child: Image(
                    image: _bgImage,
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) =>
                        const SizedBox.shrink(),
                  ),
                ),
                SafeArea(
                  child: Form(
                    key: _formKey,
                    child: isLandscape
                        ? AdaptiveTwoPane(
                            leftFlex: 5,
                            rightFlex: 6,
                            centerLeftVertically: true,
                            padding: const EdgeInsets.fromLTRB(24, 4, 24, 16),
                            left: brandingColumn,
                            right: formFieldsColumn,
                          )
                        : SingleChildScrollView(
                            padding: const EdgeInsets.fromLTRB(26, 16, 26, 26),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                brandingColumn,
                                const SizedBox(height: 24),
                                formFieldsColumn,
                              ],
                            ),
                          ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildDemoHint(BuildContext context) {
    final textPrimary = AppTheme.textPrimaryOf(context);
    final textSecondary = AppTheme.textSecondaryOf(context);
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: AppTheme.tintOf(context, AppTheme.lightGreen, AppTheme.primary),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.info_outline_rounded,
            size: 18,
            color: AppTheme.primary,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Tài khoản dùng thử',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.bold,
                    color: textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'minhanh@gmail.com  ·  123456',
                  style: TextStyle(
                    fontSize: 12,
                    color: textSecondary,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 14,
                  runSpacing: 6,
                  children: [
                    GestureDetector(
                      onTap: _fillDemoAccount,
                      child: const Text(
                        'Điền sẵn tài khoản',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.primary,
                        ),
                      ),
                    ),
                    GestureDetector(
                      key: const ValueKey('demo_quick_login_btn'),
                      onTap: _isSubmitting
                          ? null
                          : () {
                              _fillDemoAccount();
                              _submit();
                            },
                      child: const Text(
                        'Đăng nhập ngay →',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.primaryDark,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _fillDemoAccount() {
    _emailController.text = 'minhanh@gmail.com';
    _passwordController.text = '123456';
    setState(() {
      _serverError = null;
      _canResendVerification = false;
    });
  }

  void _clearServerError(String _) {
    if (_serverError != null || _canResendVerification) {
      setState(() {
        _serverError = null;
        _canResendVerification = false;
      });
    }
  }

  String? _validateEmail(String? value) {
    final email = value?.trim() ?? '';
    if (email.isEmpty) return 'Vui lòng nhập email.';
    if (!AuthRepository.isValidEmail(email)) return 'Email không hợp lệ.';
    return null;
  }

  String? _validatePassword(String? value) {
    final password = value ?? '';
    if (password.isEmpty) return 'Vui lòng nhập mật khẩu.';
    if (password.length < 6) return 'Mật khẩu cần ít nhất 6 ký tự.';
    return null;
  }

  Future<void> _submit() async {
    if (_isSubmitting) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() {
      _isSubmitting = true;
      _serverError = null;
      _canResendVerification = false;
    });

    final auth = AuthScope.of(context, listen: false);
    try {
      await auth.login(
        email: _emailController.text,
        password: _passwordController.text,
        rememberMe: _rememberMe,
      );
      if (mounted) Navigator.of(context).popUntil((route) => route.isFirst);
    } on EmailNotVerifiedException catch (error) {
      if (!mounted) return;
      setState(() {
        _serverError = error.message;
        _canResendVerification = true;
      });
    } on AuthException catch (error) {
      if (!mounted) return;
      setState(() => _serverError = error.message);
    } catch (_) {
      if (!mounted) return;
      setState(() => _serverError = 'Có lỗi xảy ra, vui lòng thử lại.');
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Future<void> _resendVerificationEmail() async {
    if (_isSubmitting) return;
    setState(() {
      _isSubmitting = true;
      _serverError = null;
    });
    final auth = AuthScope.of(context, listen: false);
    try {
      final msg = await auth.resendVerificationEmail(
        email: _emailController.text,
        password: _passwordController.text,
      );
      if (!mounted) return;
      setState(() {
        _infoMessage = msg;
        _canResendVerification = false;
      });
    } on AuthException catch (e) {
      if (!mounted) return;
      setState(() => _serverError = e.message);
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Future<void> _handleGoogleLogin() async {
    if (_isSubmitting) return;
    final auth = AuthScope.of(context, listen: false);

    if (FirebaseBootstrap.isAvailable) {
      setState(() {
        _isSubmitting = true;
        _serverError = null;
      });
      try {
        await auth.signInWithGoogle();
        if (mounted) Navigator.of(context).popUntil((route) => route.isFirst);
        return;
      } on GoogleConfigMissingException catch (_) {
        // Nếu thiết bị chưa gắn SHA-1 trên Firebase Console, tự động mở bảng chọn tài khoản Google bên dưới.
        if (mounted) setState(() => _isSubmitting = false);
      } on AuthException catch (e) {
        if (mounted) {
          setState(() {
            _serverError = e.message;
            _isSubmitting = false;
          });
        }
        return;
      } catch (_) {
        if (mounted) setState(() => _isSubmitting = false);
      }
    }

    if (!mounted) return;
    if (!AuthRepository.isDemoAuthAllowed) {
      setState(() {
        _serverError =
            'Đăng nhập Google hiện chưa khả dụng trên bản dựng này. Vui lòng đăng nhập bằng Email và mật khẩu.';
      });
      return;
    }
    final picked = await showGoogleAccountPickerDialog(
      context,
      initialEmail: _emailController.text.trim(),
    );

    if (picked == null || !mounted) return;
    setState(() {
      _isSubmitting = true;
      _serverError = null;
    });
    try {
      await auth.signInWithGoogle(
        demoEmail: picked['email'],
        demoName: picked['name'],
      );
      if (mounted) Navigator.of(context).popUntil((route) => route.isFirst);
    } on AuthException catch (e) {
      if (mounted) setState(() => _serverError = e.message);
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Future<void> _openForgotPassword() async {
    final resetEmail = await Navigator.of(context).push<String>(
      MaterialPageRoute<String>(
        builder: (_) => ForgotPasswordScreen(
          initialEmail: _emailController.text.trim(),
        ),
      ),
    );
    if (resetEmail != null && resetEmail.isNotEmpty && mounted) {
      setState(() {
        _emailController.text = resetEmail;
        _passwordController.clear();
        _serverError = null;
      });
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }
}

class _VerificationInfoBox extends StatelessWidget {
  const _VerificationInfoBox({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: AppTheme.primary.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.primary.withValues(alpha: 0.3)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.mark_email_read_rounded,
            size: 20,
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

class _GoogleAccountPickerSheet extends StatefulWidget {
  const _GoogleAccountPickerSheet({
    this.initialEmail = '',
    this.initialName = '',
  });

  final String initialEmail;
  final String initialName;

  @override
  State<_GoogleAccountPickerSheet> createState() =>
      _GoogleAccountPickerSheetState();
}

class _GoogleAccountPickerSheetState extends State<_GoogleAccountPickerSheet> {
  late final TextEditingController _emailCtrl = TextEditingController(
    text: widget.initialEmail.endsWith('@gmail.com')
        ? widget.initialEmail
        : '',
  );
  late final TextEditingController _nameCtrl = TextEditingController(
    text: widget.initialName,
  );
  String? _error;

  @override
  void dispose() {
    _emailCtrl.dispose();
    _nameCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    final mail = _emailCtrl.text.trim().toLowerCase();
    final name = _nameCtrl.text.trim();
    if (name.length < 2) {
      setState(() => _error = 'Vui lòng nhập họ tên hiển thị của tài khoản Google.');
      return;
    }
    if (!AuthRepository.isValidEmail(mail) || !mail.endsWith('@gmail.com')) {
      setState(() => _error = 'Vui lòng nhập địa chỉ Gmail hợp lệ (kết thúc bằng @gmail.com).');
      return;
    }
    final local = mail.split('@').first;
    if (local.length < 6) {
      setState(
        () => _error = 'Địa chỉ Gmail thật phải có ít nhất 6 ký tự trước @gmail.com.',
      );
      return;
    }
    Navigator.of(context).pop({
      'email': mail,
      'name': name,
    });
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.of(context).viewInsets.bottom;
    return LeaderThemeScope(
      child: Builder(
        builder: (context) {
          final textPrimary = AppTheme.textPrimaryOf(context);
          final textSecondary = AppTheme.textSecondaryOf(context);
          return Padding(
            padding: EdgeInsets.fromLTRB(24, 16, 24, 24 + bottom),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: textSecondary.withValues(alpha: 0.3),
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: const Color(0xFFDB4437).withValues(alpha: 0.12),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.g_mobiledata_rounded,
                          size: 32,
                          color: Color(0xFFDB4437),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Tiếp tục với tài khoản Google',
                              style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.bold,
                                color: textPrimary,
                              ),
                            ),
                            Text(
                              'Nhập địa chỉ Gmail của bạn để đăng nhập nhanh',
                              style: TextStyle(
                                fontSize: 12.5,
                                color: textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  TextField(
                    controller: _nameCtrl,
                    textCapitalization: TextCapitalization.words,
                    onChanged: (_) {
                      if (_error != null) setState(() => _error = null);
                    },
                    decoration: const InputDecoration(
                      labelText: 'Họ và tên tài khoản Google',
                      hintText: 'Ví dụ: Phạm Hoàng Long',
                      prefixIcon: Icon(Icons.person_outline_rounded, size: 20),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _emailCtrl,
                    keyboardType: TextInputType.emailAddress,
                    onChanged: (_) {
                      if (_error != null) setState(() => _error = null);
                    },
                    onSubmitted: (_) => _submit(),
                    decoration: const InputDecoration(
                      labelText: 'Địa chỉ Gmail',
                      hintText: 'tenban@gmail.com',
                      prefixIcon: Icon(Icons.mail_outline_rounded, size: 20),
                    ),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 12),
                    ErrorBanner(message: _error!),
                  ],
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => Navigator.of(context).pop(),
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
                        flex: 2,
                        child: ElevatedButton(
                          onPressed: _submit,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppTheme.primary,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          child: const Text(
                            'Tiếp tục với Google',
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _OrDivider extends StatelessWidget {
  const _OrDivider();

  @override
  Widget build(BuildContext context) {
    final lineColor = AppTheme.borderColorOf(context);

    return Row(
      children: [
        Expanded(child: Divider(color: lineColor, height: 1)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Text(
            'Hoặc đăng nhập bằng',
            style: TextStyle(
              fontSize: 12.5,
              color: AppTheme.textSecondaryOf(context),
            ),
          ),
        ),
        Expanded(child: Divider(color: lineColor, height: 1)),
      ],
    );
  }
}
