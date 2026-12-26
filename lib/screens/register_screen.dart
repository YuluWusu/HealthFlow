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
import 'login_screen.dart';

/// Màn hình đăng ký tài khoản.
///
/// - Khi đăng ký bằng Email/Gmail + Mật khẩu: kiểm tra chặt quy tắc Gmail thật,
///   gửi email kích hoạt (`sendEmailVerification`) tới hộp thư thật của người dùng,
///   và chuyển qua `LoginScreen`.
/// - Khi đăng ký bằng nút Google: nếu thiết bị chưa cấu hình SHA-1 trên Firebase Console,
///   tự động mở bảng chọn tài khoản Google để hoàn tất đăng ký 1 chạm và đi vào Onboarding.
class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _fullNameController = TextEditingController();
  final _displayNameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();

  bool _isSubmitting = false;
  bool _acceptedTerms = false;
  bool _showTermsError = false;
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
    _fullNameController.dispose();
    _displayNameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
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

          final fullNameField = AppTextField(
            label: 'Họ và tên đầy đủ',
            hint: 'Ví dụ: Nguyễn Minh Anh',
            icon: Icons.badge_outlined,
            controller: _fullNameController,
            keyboardType: TextInputType.name,
            enabled: !_isSubmitting,
            onChanged: _clearServerError,
            validator: _validateName,
          );
          final displayNameField = AppTextField(
            label: 'Tên hiển thị (tùy chọn)',
            hint: 'Ví dụ: Minh Anh (bỏ trống sẽ tự lấy theo họ tên)',
            icon: Icons.person_outline_rounded,
            controller: _displayNameController,
            keyboardType: TextInputType.name,
            enabled: !_isSubmitting,
            onChanged: _clearServerError,
          );
          final emailField = AppTextField(
            label: 'Email / Gmail thật',
            hint: 'Nhập địa chỉ Gmail đang sử dụng của bạn',
            icon: Icons.mail_outline_rounded,
            controller: _emailController,
            keyboardType: TextInputType.emailAddress,
            enabled: !_isSubmitting,
            onChanged: _clearServerError,
            validator: _validateEmail,
          );
          final passwordField = AppTextField(
            label: 'Mật khẩu',
            hint: 'Ít nhất 6 ký tự',
            icon: Icons.lock_outline_rounded,
            controller: _passwordController,
            isPassword: true,
            enabled: !_isSubmitting,
            onChanged: _clearServerError,
            validator: _validatePassword,
          );
          final confirmField = AppTextField(
            label: 'Nhập lại mật khẩu',
            hint: 'Nhập khớp mật khẩu ở trên',
            icon: Icons.lock_reset_rounded,
            controller: _confirmController,
            isPassword: true,
            enabled: !_isSubmitting,
            textInputAction: TextInputAction.done,
            onChanged: _clearServerError,
            onFieldSubmitted: (_) => _submit(),
            validator: _validateConfirm,
          );

          final socialAndLoginFooter = Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const _OrDivider(),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: SocialButton(
                      label: 'Google',
                      icon: Icons.g_mobiledata_rounded,
                      iconColor: const Color(0xFFDB4437),
                      onPressed: _isSubmitting ? null : _handleGoogleSignUp,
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
                                  'Đăng ký Apple chỉ hỗ trợ trên thiết bị iOS/macOS.',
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
                    'Đã có tài khoản? ',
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
                                builder: (_) => const LoginScreen(),
                              ),
                            ),
                    child: const Text(
                      'Đăng nhập',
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
                            leftFlex: 4,
                            rightFlex: 7,
                            centerLeftVertically: false,
                            padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                            left: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const InlineLandscapeHeader(
                                  title: 'Tạo tài khoản',
                                ),
                                Text(
                                  'Sử dụng địa chỉ Gmail thật để nhận liên kết xác thực tài khoản và đồng bộ dữ liệu trên mọi thiết bị.',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    height: 1.45,
                                    color: textSecondary,
                                  ),
                                ),
                                const SizedBox(height: 16),
                                socialAndLoginFooter,
                              ],
                            ),
                            right: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(child: fullNameField),
                                    const SizedBox(width: 12),
                                    Expanded(child: displayNameField),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                emailField,
                                const SizedBox(height: 12),
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(child: passwordField),
                                    const SizedBox(width: 12),
                                    Expanded(child: confirmField),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                _buildTermsCheckbox(context),
                                if (_serverError != null) ...[
                                  const SizedBox(height: 10),
                                  ErrorBanner(message: _serverError!),
                                ],
                                const SizedBox(height: 14),
                                PrimaryButton(
                                  label: 'Đăng ký',
                                  isLoading: _isSubmitting,
                                  onPressed: _submit,
                                ),
                              ],
                            ),
                          )
                        : SingleChildScrollView(
                            padding: const EdgeInsets.fromLTRB(26, 12, 26, 26),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Text(
                                  'Tạo tài khoản',
                                  style: TextStyle(
                                    fontSize: 26,
                                    fontWeight: FontWeight.bold,
                                    color: textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  'Sử dụng địa chỉ Gmail thật để nhận liên kết xác thực tài khoản',
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    color: textSecondary,
                                  ),
                                ),
                                const SizedBox(height: 24),
                                fullNameField,
                                const SizedBox(height: 15),
                                displayNameField,
                                const SizedBox(height: 15),
                                emailField,
                                const SizedBox(height: 15),
                                passwordField,
                                const SizedBox(height: 15),
                                confirmField,
                                const SizedBox(height: 14),
                                _buildTermsCheckbox(context),
                                if (_serverError != null) ...[
                                  const SizedBox(height: 12),
                                  ErrorBanner(message: _serverError!),
                                ],
                                const SizedBox(height: 20),
                                PrimaryButton(
                                  label: 'Đăng ký',
                                  isLoading: _isSubmitting,
                                  onPressed: _submit,
                                ),
                                const SizedBox(height: 22),
                                socialAndLoginFooter,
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

  Widget _buildTermsCheckbox(BuildContext context) {
    final hasError = _showTermsError && !_acceptedTerms;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              height: 30,
              width: 30,
              child: Checkbox(
                value: _acceptedTerms,
                activeColor: AppTheme.primary,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(6),
                ),
                onChanged: _isSubmitting
                    ? null
                    : (value) => setState(() {
                          _acceptedTerms = value ?? false;
                          _showTermsError = false;
                        }),
              ),
            ),
            const SizedBox(width: 4),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  'Tôi đồng ý với Điều khoản sử dụng và Chính sách bảo mật của HealthFlow',
                  style: TextStyle(
                    fontSize: 12.5,
                    height: 1.4,
                    color: AppTheme.textSecondaryOf(context),
                  ),
                ),
              ),
            ),
          ],
        ),
        if (hasError)
          const Padding(
            padding: EdgeInsets.only(left: 34, top: 2),
            child: Text(
              'Bạn cần đồng ý với điều khoản để tiếp tục.',
              style: TextStyle(fontSize: 11.5, color: AppTheme.danger),
            ),
          ),
      ],
    );
  }

  void _clearServerError(String _) {
    if (_serverError != null) {
      setState(() => _serverError = null);
    }
  }

  String? _validateName(String? value) {
    final name = value?.trim() ?? '';
    if (name.isEmpty) return 'Vui lòng nhập họ và tên.';
    if (name.length < 2) return 'Họ và tên quá ngắn.';
    return null;
  }

  String? _validateEmail(String? value) {
    final email = value?.trim().toLowerCase() ?? '';
    if (email.isEmpty) return 'Vui lòng nhập email.';
    if (!AuthRepository.isValidEmail(email)) return 'Email không hợp lệ.';
    if (email.endsWith('@gmail.com') || email.endsWith('@googlemail.com')) {
      final local = email.split('@').first;
      if (local.length < 6 || local.length > 30) {
        return 'Địa chỉ Gmail thật phải có từ 6 đến 30 ký tự trước @gmail.com.';
      }
      if (local.startsWith('.') ||
          local.endsWith('.') ||
          local.contains('..') ||
          !RegExp(r'^[a-z0-9.]+$').hasMatch(local)) {
        return 'Địa chỉ Gmail chứa ký tự không hợp lệ.';
      }
    }
    return null;
  }

  String? _validatePassword(String? value) {
    final password = value ?? '';
    if (password.isEmpty) return 'Vui lòng nhập mật khẩu.';
    if (password.length < 6) return 'Mật khẩu cần ít nhất 6 ký tự.';
    return null;
  }

  String? _validateConfirm(String? value) {
    if ((value ?? '').isEmpty) return 'Vui lòng nhập lại mật khẩu.';
    if (value != _passwordController.text) {
      return 'Mật khẩu nhập lại không khớp.';
    }
    return null;
  }

  Future<void> _submit() async {
    if (_isSubmitting) return;

    final formValid = _formKey.currentState?.validate() ?? false;
    setState(() {
      _showTermsError = !_acceptedTerms;
      _serverError = null;
    });
    if (!formValid || !_acceptedTerms) return;

    setState(() => _isSubmitting = true);

    final auth = AuthScope.of(context, listen: false);
    final navigator = Navigator.of(context);
    final registeredEmail = _emailController.text.trim().toLowerCase();

    try {
      await auth.register(
        fullName: _fullNameController.text,
        displayName: _displayNameController.text,
        email: registeredEmail,
        password: _passwordController.text,
        confirmPassword: _confirmController.text,
      );
      if (!mounted) return;
      final notice = FirebaseBootstrap.isAvailable
          ? 'Đã gửi liên kết kích hoạt tới hộp thư $registeredEmail. Vui lòng mở Gmail (kiểm tra cả mục Thư rác / Spam) và bấm vào đường dẫn xác thực trước khi đăng nhập.'
          : 'Đăng ký thành công! Vui lòng đăng nhập để bắt đầu thiết lập hồ sơ.';
      navigator.pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => LoginScreen(
            initialEmail: registeredEmail,
            verificationNotice: notice,
          ),
        ),
      );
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

  Future<void> _handleGoogleSignUp() async {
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
            'Đăng ký Google hiện chưa khả dụng trên bản dựng này. Vui lòng đăng ký bằng Email và mật khẩu.';
      });
      return;
    }
    final picked = await showGoogleAccountPickerDialog(
      context,
      initialEmail: _emailController.text.trim(),
      initialName: _fullNameController.text.trim(),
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

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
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
        Flexible(
          flex: 3,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                'Hoặc đăng ký nhanh',
                maxLines: 1,
                style: TextStyle(
                  fontSize: 12,
                  color: AppTheme.textSecondaryOf(context),
                ),
              ),
            ),
          ),
        ),
        Expanded(child: Divider(color: lineColor, height: 1)),
      ],
    );
  }
}
