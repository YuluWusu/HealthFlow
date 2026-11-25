import 'package:flutter/material.dart';

import '../data/auth_repository.dart';
import '../data/auth_scope.dart';
import '../services/firebase_bootstrap.dart';
import '../theme/app_theme.dart';
import '../widgets/app_buttons.dart';
import '../widgets/app_text_field.dart';
import '../widgets/error_banner.dart';
import '../widgets/fitlife_logo.dart';
import 'forgot_password_screen.dart';
import 'register_screen.dart';

/// Màn hình đăng nhập.
///
/// Hỗ trợ điền sẵn [initialEmail] khi người dùng vừa hoàn tất đăng ký hoặc
/// khôi phục mật khẩu.
class LoginScreen extends StatefulWidget {
  const LoginScreen({
    super.key,
    this.initialEmail = '',
  });

  final String initialEmail;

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
  String? _serverError;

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
    final textPrimary = AppTheme.textPrimaryOf(context);
    final textSecondary = AppTheme.textSecondaryOf(context);
    final isDark = AppTheme.isDark(context);

    return Scaffold(
      extendBodyBehindAppBar: true,
      backgroundColor: AppTheme.backgroundOf(context),
      appBar: AppBar(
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
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(26, 16, 26, 26),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Center(child: FitLifeLogo(size: 56)),
                    const SizedBox(height: 20),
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
                    const SizedBox(height: 28),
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
                        Text(
                          'Ghi nhớ đăng nhập',
                          style: TextStyle(
                            fontSize: 13,
                            color: textSecondary,
                          ),
                        ),
                        const Spacer(),
                        TextButton(
                          onPressed:
                              _isSubmitting ? null : _openForgotPassword,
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
                    const SizedBox(height: 20),
                    PrimaryButton(
                      label: 'Đăng nhập',
                      isLoading: _isSubmitting,
                      onPressed: _submit,
                    ),
                    const SizedBox(height: 16),
                    if (!_isSubmitting) _buildDemoHint(context),
                    const SizedBox(height: 22),
                    const _OrDivider(),
                    const SizedBox(height: 18),
                    Row(
                      children: [
                        Expanded(
                          child: SocialButton(
                            label: 'Google',
                            icon: Icons.g_mobiledata_rounded,
                            iconColor: const Color(0xFFDB4437),
                            onPressed:
                                _isSubmitting ? null : _handleGoogleLogin,
                          ),
                        ),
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
                    ),
                    const SizedBox(height: 22),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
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
                ),
              ),
            ),
          ),
        ],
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
                GestureDetector(
                  onTap: _fillDemoAccount,
                  child: const Text(
                    'Điền sẵn tài khoản này',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.primary,
                    ),
                  ),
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
    setState(() => _serverError = null);
  }

  void _clearServerError(String _) {
    if (_serverError != null) {
      setState(() => _serverError = null);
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
    });

    final auth = AuthScope.of(context, listen: false);
    try {
      await auth.login(
        email: _emailController.text,
        password: _passwordController.text,
        rememberMe: _rememberMe,
      );
      if (mounted) Navigator.of(context).popUntil((route) => route.isFirst);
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
      } on AuthException catch (e) {
        if (mounted) setState(() => _serverError = e.message);
      } catch (_) {
        if (mounted) {
          setState(
            () => _serverError = 'Không thể đăng nhập bằng Google lúc này.',
          );
        }
      } finally {
        if (mounted) setState(() => _isSubmitting = false);
      }
      return;
    }

    final picked = await showDialog<Map<String, String>>(
      context: context,
      builder: (_) => const _DemoGoogleDialog(),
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

class _DemoGoogleDialog extends StatefulWidget {
  const _DemoGoogleDialog();

  @override
  State<_DemoGoogleDialog> createState() => _DemoGoogleDialogState();
}

class _DemoGoogleDialogState extends State<_DemoGoogleDialog> {
  final _emailCtrl = TextEditingController(text: 'google.demo@gmail.com');
  final _nameCtrl = TextEditingController(text: 'Tài khoản Google');

  @override
  void dispose() {
    _emailCtrl.dispose();
    _nameCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Đăng nhập Google (Dùng thử)'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Chọn thông tin tài khoản Google để trải nghiệm ngay trên thiết bị:',
            style: TextStyle(
              fontSize: 12.5,
              color: AppTheme.textSecondaryOf(context),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _nameCtrl,
            decoration: const InputDecoration(labelText: 'Họ và tên'),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _emailCtrl,
            keyboardType: TextInputType.emailAddress,
            decoration: const InputDecoration(labelText: 'Địa chỉ Gmail'),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Hủy'),
        ),
        ElevatedButton(
          onPressed: () => Navigator.of(context).pop({
            'email': _emailCtrl.text.trim(),
            'name': _nameCtrl.text.trim(),
          }),
          child: const Text('Tiếp tục'),
        ),
      ],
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
