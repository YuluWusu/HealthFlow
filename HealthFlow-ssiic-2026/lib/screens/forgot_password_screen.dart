import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/auth_repository.dart';
import '../data/auth_scope.dart';
import '../theme/app_theme.dart';
import '../widgets/adaptive_layout.dart';
import '../widgets/app_buttons.dart';
import '../widgets/app_card.dart';
import '../widgets/app_text_field.dart';
import '../widgets/error_banner.dart';

enum _ForgotStage {
  enterEmail,
  verifyInboxLink,
  setNewPassword,
}

/// Số điện thoại chuẩn hóa cho liên kết xác minh an toàn.
///
/// Luồng bảo mật chống spam / đổi trộm mật khẩu tài khoản khác:
/// 1. Người dùng nhập Email và bấm **"Xác minh tài khoản"** -> Hệ thống kiểm tra
///    tài khoản và gửi trực tiếp liên kết xác minh đặt lại mật khẩu vào hộp thư
///    Gmail (kèm bộ đếm chống spam 45 giây, không tiết lộ tên chủ tài khoản và
///    tuyệt đối không nhảy thẳng sang đổi mật khẩu).
/// 2. Người dùng xác nhận quyền sở hữu hộp thư bằng cách dán liên kết nhận được
///    trong Gmail (hoặc hoàn tất ngay trên liên kết của Google).
/// 3. Chỉ khi mã xác minh hợp lệ mới mở khóa biểu mẫu đặt lại mật khẩu mới.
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
  final _tokenFormKey = GlobalKey<FormState>();
  final _passwordFormKey = GlobalKey<FormState>();

  late final TextEditingController _emailController =
      TextEditingController(text: widget.initialEmail);
  final _tokenController = TextEditingController();
  final _newPasswordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  _ForgotStage _stage = _ForgotStage.enterEmail;
  String _targetEmail = '';
  String? _verifiedOobCode;
  bool _isBusy = false;
  int _cooldownSeconds = 0;
  Timer? _cooldownTimer;
  String? _errorMessage;
  String? _infoMessage;

  @override
  void dispose() {
    _cooldownTimer?.cancel();
    _emailController.dispose();
    _tokenController.dispose();
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  void _startCooldown(int seconds) {
    _cooldownTimer?.cancel();
    setState(() => _cooldownSeconds = seconds);
    if (seconds <= 0) return;
    _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_cooldownSeconds <= 1) {
        timer.cancel();
        setState(() => _cooldownSeconds = 0);
      } else {
        setState(() => _cooldownSeconds--);
      }
    });
  }

  /// Bước 1: Bấm "Xác minh tài khoản" -> gửi liên kết đặt lại vào hộp thư Gmail.
  Future<void> _sendVerificationToInbox() async {
    if (_isBusy) return;
    if (_stage == _ForgotStage.enterEmail &&
        !(_emailFormKey.currentState?.validate() ?? false)) {
      return;
    }

    final email = (_stage == _ForgotStage.enterEmail
            ? _emailController.text
            : _targetEmail)
        .trim()
        .toLowerCase();

    setState(() {
      _isBusy = true;
      _errorMessage = null;
      _infoMessage = null;
    });

    final auth = AuthScope.of(context, listen: false);
    try {
      final msg = await auth.sendPasswordResetLink(email);
      if (!mounted) return;
      final wait = auth.remainingResetCooldownSeconds(email);
      setState(() {
        _targetEmail = email;
        _stage = _ForgotStage.verifyInboxLink;
        _infoMessage = msg;
        _isBusy = false;
      });
      _startCooldown(wait > 0 ? wait : 45);
    } on AuthException catch (e) {
      if (!mounted) return;
      final wait = auth.remainingResetCooldownSeconds(email);
      if (wait > 0) _startCooldown(wait);
      setState(() {
        _errorMessage = e.message;
        _isBusy = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorMessage =
            'Không thể gửi liên kết xác minh lúc này. Vui lòng thử lại.';
        _isBusy = false;
      });
    }
  }

  Future<void> _pasteFromClipboard() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text?.trim() ?? '';
    if (!mounted) return;
    if (text.isEmpty) {
      setState(() => _errorMessage = 'Bộ nhớ tạm hiện đang trống.');
      return;
    }
    setState(() {
      _tokenController.text = text;
      _errorMessage = null;
    });
  }

  /// Bước 2: Xác nhận liên kết / mã xác minh từ hộp thư Gmail -> mở khóa đổi mật khẩu.
  Future<void> _confirmInboxToken() async {
    if (_isBusy) return;
    if (!(_tokenFormKey.currentState?.validate() ?? false)) return;

    setState(() {
      _isBusy = true;
      _errorMessage = null;
      _infoMessage = null;
    });

    final auth = AuthScope.of(context, listen: false);
    try {
      final code = await auth.verifyPasswordResetToken(
        email: _targetEmail,
        linkOrCode: _tokenController.text,
      );
      if (!mounted) return;
      setState(() {
        _verifiedOobCode = code;
        _stage = _ForgotStage.setNewPassword;
        _infoMessage =
            'Đã xác minh chính chủ hộp thư $_targetEmail! Bây giờ bạn có thể đặt mật khẩu mới.';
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
        _errorMessage = 'Không thể xác minh liên kết lúc này. Vui lòng thử lại.';
        _isBusy = false;
      });
    }
  }

  /// Bước 3: Lưu mật khẩu mới sau khi đã xác minh hộp thư thành công.
  Future<void> _submitNewPassword() async {
    if (_isBusy || _verifiedOobCode == null) return;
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
      await auth.confirmPasswordResetWithToken(
        email: _targetEmail,
        oobCode: _verifiedOobCode!,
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
      navigator.pop(_targetEmail);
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
    final isLandscape = AdaptiveLayout.isLandscape(context);
    final verified = _stage == _ForgotStage.setNewPassword;

    final titleText = switch (_stage) {
      _ForgotStage.enterEmail => 'Kiểm tra tài khoản đã đăng ký',
      _ForgotStage.verifyInboxLink => 'Xác nhận liên kết trong Gmail',
      _ForgotStage.setNewPassword => 'Tạo mật khẩu mới',
    };

    final subtitleText = switch (_stage) {
      _ForgotStage.enterEmail =>
        'Nhập đúng địa chỉ Gmail bạn đã đăng ký. Hệ thống sẽ gửi liên kết xác minh tới hộp thư để bảo vệ tài khoản của bạn.',
      _ForgotStage.verifyInboxLink =>
        'Chúng tôi vừa gửi liên kết xác minh tới $_targetEmail. Sao chép liên kết trong thư để mở khóa đổi mật khẩu tại đây (hoặc bấm trực tiếp liên kết trong Gmail).',
      _ForgotStage.setNewPassword =>
        'Xác minh hộp thư hoàn tất! Hãy nhập mật khẩu mới cho tài khoản $_targetEmail.',
    };

    final headerBlock = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Flexible(
              child: _StepPill(
                number: '1',
                label: 'Xác minh email',
                active: true,
                done: verified,
              ),
            ),
            Expanded(
              child: Container(
                height: 2,
                margin: const EdgeInsets.symmetric(horizontal: 8),
                color: verified
                    ? AppTheme.primary
                    : textSecondary.withValues(alpha: 0.25),
              ),
            ),
            Flexible(
              child: _StepPill(
                number: '2',
                label: 'Đặt mật khẩu mới',
                active: verified,
                done: false,
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
        Center(
          child: Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: AppTheme.primary.withValues(alpha: 0.14),
              shape: BoxShape.circle,
            ),
            child: Icon(
              switch (_stage) {
                _ForgotStage.enterEmail => Icons.mark_email_read_outlined,
                _ForgotStage.verifyInboxLink => Icons.forward_to_inbox_rounded,
                _ForgotStage.setNewPassword => Icons.lock_reset_rounded,
              },
              size: 32,
              color: AppTheme.primary,
            ),
          ),
        ),
        const SizedBox(height: 14),
        Text(
          titleText,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 21,
            fontWeight: FontWeight.bold,
            color: textPrimary,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          subtitleText,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 13.5,
            height: 1.45,
            color: textSecondary,
          ),
        ),
      ],
    );

    final formBlock = switch (_stage) {
      _ForgotStage.enterEmail => _buildEnterEmailForm(),
      _ForgotStage.verifyInboxLink =>
        _buildVerifyInboxForm(textPrimary, textSecondary),
      _ForgotStage.setNewPassword =>
        _buildNewPasswordForm(textPrimary, textSecondary),
    };

    return Scaffold(
      appBar: isLandscape
          ? null
          : AppBar(
              leading: IconButton(
                onPressed: () => Navigator.of(context).maybePop(),
                icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
                tooltip: 'Quay lại',
              ),
              title: const Text('Khôi phục mật khẩu'),
            ),
      body: SafeArea(
        child: isLandscape
            ? AdaptiveTwoPane(
                leftFlex: 5,
                rightFlex: 6,
                centerLeftVertically: false,
                left: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const InlineLandscapeHeader(title: 'Khôi phục mật khẩu'),
                    headerBlock,
                  ],
                ),
                right: formBlock,
              )
            : SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 12, 24, 28),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    headerBlock,
                    const SizedBox(height: 26),
                    formBlock,
                  ],
                ),
              ),
      ),
    );
  }

  Widget _buildEnterEmailForm() {
    return Form(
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
            onFieldSubmitted: (_) => _sendVerificationToInbox(),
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
          const SizedBox(height: 20),
          PrimaryButton(
            label: 'Xác minh tài khoản',
            icon: Icons.verified_user_outlined,
            isLoading: _isBusy,
            onPressed: _sendVerificationToInbox,
          ),
        ],
      ),
    );
  }

  Widget _buildVerifyInboxForm(Color textPrimary, Color textSecondary) {
    return Form(
      key: _tokenFormKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppCard(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                const Icon(
                  Icons.mark_email_unread_outlined,
                  color: AppTheme.primary,
                  size: 22,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    _targetEmail,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: textPrimary,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: _isBusy
                      ? null
                      : () => setState(() {
                            _stage = _ForgotStage.enterEmail;
                            _tokenController.clear();
                            _errorMessage = null;
                            _infoMessage = null;
                          }),
                  child: const Text('Đổi email'),
                ),
              ],
            ),
          ),
          if (_infoMessage != null) ...[
            const SizedBox(height: 14),
            _SuccessBanner(message: _infoMessage!),
          ],
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: AppTextField(
                  label: 'Liên kết hoặc mã xác minh từ Gmail',
                  hint: 'Dán liên kết khôi phục trong email vào đây...',
                  icon: Icons.link_rounded,
                  controller: _tokenController,
                  textInputAction: TextInputAction.done,
                  enabled: !_isBusy,
                  onChanged: (_) {
                    if (_errorMessage != null) {
                      setState(() => _errorMessage = null);
                    }
                  },
                  onFieldSubmitted: (_) => _confirmInboxToken(),
                  validator: (val) {
                    if ((val ?? '').trim().isEmpty) {
                      return 'Vui lòng dán liên kết xác minh từ hộp thư Gmail.';
                    }
                    return null;
                  },
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                height: 50,
                child: OutlinedButton.icon(
                  onPressed: _isBusy ? null : _pasteFromClipboard,
                  icon: const Icon(Icons.content_paste_rounded, size: 17),
                  label: const Text('Dán'),
                ),
              ),
            ],
          ),
          if (_errorMessage != null) ...[
            const SizedBox(height: 14),
            ErrorBanner(message: _errorMessage!),
          ],
          const SizedBox(height: 18),
          PrimaryButton(
            label: 'Xác nhận & Đổi mật khẩu',
            icon: Icons.lock_open_rounded,
            isLoading: _isBusy,
            onPressed: _confirmInboxToken,
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: _isBusy
                ? null
                : () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'Hãy nhập mật khẩu mới bạn vừa đặt để đăng nhập.',
                        ),
                      ),
                    );
                    Navigator.of(context).pop(_targetEmail);
                  },
            icon: const Icon(Icons.login_rounded, size: 18),
            label: const Text('Đã đổi mật khẩu trên liên kết Gmail'),
          ),
          const SizedBox(height: 8),
          Center(
            child: TextButton.icon(
              onPressed: (_isBusy || _cooldownSeconds > 0)
                  ? null
                  : _sendVerificationToInbox,
              icon: const Icon(Icons.refresh_rounded, size: 17),
              label: Text(
                _cooldownSeconds > 0
                    ? 'Gửi lại liên kết sau ${_cooldownSeconds}s'
                    : 'Chưa nhận được thư? Gửi lại liên kết',
                style: TextStyle(
                  fontSize: 12.5,
                  color: _cooldownSeconds > 0 ? textSecondary : AppTheme.primary,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNewPasswordForm(Color textPrimary, Color textSecondary) {
    return Form(
      key: _passwordFormKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppCard(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: AppTheme.primary.withValues(alpha: 0.15),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.verified_rounded,
                    color: AppTheme.primary,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Đã xác minh hộp thư chính chủ',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.bold,
                          color: textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _targetEmail,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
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
          ),
          const SizedBox(height: 16),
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
          const SizedBox(height: 14),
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
          const SizedBox(height: 20),
          PrimaryButton(
            label: 'Lưu mật khẩu mới',
            icon: Icons.check_circle_outline_rounded,
            isLoading: _isBusy,
            onPressed: _submitNewPassword,
          ),
        ],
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
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: active ? FontWeight.w700 : FontWeight.w500,
              color: active ? AppTheme.textPrimaryOf(context) : color,
            ),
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
