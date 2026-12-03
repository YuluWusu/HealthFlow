import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/auth_scope.dart';
import '../services/audio_service.dart';
import '../services/direct_mail_service.dart';
import '../services/firebase_bootstrap.dart';
import '../theme/app_theme.dart';
import '../widgets/adaptive_layout.dart';
import '../widgets/app_card.dart';
import 'about_team_screen.dart';

/// Phiên bản hiển thị hiện tại của ứng dụng (đồng bộ với `pubspec.yaml`).
const String kHealthFlowVersion = '2.0.0 · HUIT Calisthenics';

/// Email nhận góp ý / hỗ trợ của nhóm phát triển.
const String kSupportEmail = 'yuluwusu@gmail.com';

/// Số điện thoại hỗ trợ trực tiếp.
const String kSupportPhoneDisplay = '+84 357 534 303';
const String kSupportPhoneTel = '+84357534303';

/// Màn hình Trợ giúp & Hỗ trợ riêng:
/// - Thông tin liên hệ trực tiếp (bấm vào số điện thoại mở thẳng ứng dụng Gọi điện)
/// - Gửi yêu cầu / góp ý / đánh giá trực tiếp ngay trong ứng dụng tới [kSupportEmail]
///   mà không cần chuyển sang ứng dụng Gmail để bấm gửi lại lần hai
///   (đồng thời lưu bản sao lên Cloud Firestore khi khả dụng)
/// - Câu hỏi thường gặp (FAQ)
class HelpSupportScreen extends StatefulWidget {
  const HelpSupportScreen({super.key});

  /// Tùy biến hàm mở đường dẫn bên ngoài để phục vụ kiểm thử tự động.
  static Future<bool> Function(Uri uri)? debugUrlLauncher;

  @override
  State<HelpSupportScreen> createState() => _HelpSupportScreenState();
}

class _HelpSupportScreenState extends State<HelpSupportScreen> {
  static const List<String> _categories = [
    'Góp ý tính năng',
    'Báo lỗi',
    'Đánh giá ứng dụng',
    'Hỗ trợ tài khoản',
  ];

  final _subjectController = TextEditingController();
  final _messageController = TextEditingController();
  final _messageFocusNode = FocusNode();

  String _category = _categories.first;
  int _rating = 5;
  bool _isSending = false;
  String? _error;
  String? _successNotice;

  @override
  void dispose() {
    _subjectController.dispose();
    _messageController.dispose();
    _messageFocusNode.dispose();
    super.dispose();
  }

  Future<void> _copyText(String value, String label) async {
    await Clipboard.setData(ClipboardData(text: value));
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text('Đã sao chép $label: $value')),
      );
  }

  /// Bấm vào dòng Điện thoại -> mở ngay ứng dụng Gọi điện của máy trỏ tới số hỗ trợ.
  Future<void> _dialSupportPhone() async {
    AudioService().playTap();
    final telUri = Uri(scheme: 'tel', path: kSupportPhoneTel);
    var opened = false;
    try {
      final customLauncher = HelpSupportScreen.debugUrlLauncher;
      if (customLauncher != null) {
        opened = await customLauncher(telUri);
      } else {
        opened = await launchUrl(
          telUri,
          mode: LaunchMode.externalApplication,
        );
      }
    } catch (_) {
      opened = false;
    }

    if (!opened && mounted) {
      await _copyText(kSupportPhoneDisplay, 'số điện thoại');
    }
  }

  /// Gửi góp ý trực tiếp ngay trong ứng dụng (không mở app Gmail bên ngoài).
  Future<void> _sendFeedbackDirectly() async {
    if (_isSending) return;
    final subjectInput = _subjectController.text.trim();
    final bodyInput = _messageController.text.trim();

    if (bodyInput.length < 10) {
      setState(() {
        _error = 'Vui lòng nhập nội dung chi tiết tối thiểu 10 ký tự.';
        _successNotice = null;
      });
      return;
    }

    FocusScope.of(context).unfocus();
    AudioService().playTap();
    setState(() {
      _isSending = true;
      _error = null;
      _successNotice = null;
    });

    final user = AuthScope.of(context, listen: false).currentUser;
    final senderName = user?.effectiveDisplayName ?? 'Người dùng HealthFlow';
    final senderEmail = user?.email ?? 'Chưa đăng nhập';
    final subject = subjectInput.isNotEmpty
        ? '[HealthFlow v$kHealthFlowVersion · $_category] $subjectInput'
        : '[HealthFlow v$kHealthFlowVersion · $_category] Góp ý từ $senderName';

    var savedToCloud = false;
    final firestore = FirebaseBootstrap.firestore;
    final fbUser = FirebaseBootstrap.auth?.currentUser;
    if (firestore != null && fbUser != null) {
      try {
        await firestore.collection('support_feedback').add({
          'userId': fbUser.uid,
          'userEmail': senderEmail,
          'userName': senderName,
          'category': _category,
          'rating': _rating,
          'subject': subjectInput,
          'message': bodyInput,
          'appVersion': kHealthFlowVersion,
          'createdAt': FieldValue.serverTimestamp(),
        });
        savedToCloud = true;
      } catch (_) {}
    }

    final mailResult = await DirectMailService.instance.sendSupportEmail(
      targetEmail: kSupportEmail,
      senderName: senderName,
      senderEmail: senderEmail,
      category: _category,
      rating: _rating,
      subject: subject,
      body: bodyInput,
      appVersion: kHealthFlowVersion,
    );

    if (!mounted) return;
    setState(() => _isSending = false);

    if (mailResult.sent || savedToCloud) {
      AudioService().playSuccess();
      _subjectController.clear();
      _messageController.clear();
      final msg = mailResult.sent
          ? mailResult.message
          : 'Đã ghi nhận yêu cầu hỗ trợ của bạn lên hệ thống đám mây HealthFlow!';
      setState(() => _successNotice = msg);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(msg)));
    } else {
      setState(() => _error = mailResult.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final textPrimary = AppTheme.textPrimaryOf(context);
    final textSecondary = AppTheme.textSecondaryOf(context);

    return LeaderThemeScope(
      child: Builder(
        builder: (context) {
          final isLandscape = AdaptiveLayout.isLandscape(context);

          final contactCard = AppCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Liên hệ trực tiếp',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: textPrimary,
                  ),
                ),
                const SizedBox(height: 12),
                _ContactRow(
                  icon: Icons.mail_outline_rounded,
                  title: 'Gmail hỗ trợ',
                  value: kSupportEmail,
                  trailingIcon: Icons.edit_note_rounded,
                  trailingLabel: 'Soạn dưới đây',
                  onTap: () {
                    AudioService().playTap();
                    _messageFocusNode.requestFocus();
                  },
                  onLongPress: () => _copyText(kSupportEmail, 'email hỗ trợ'),
                ),
                const Divider(height: 20),
                _ContactRow(
                  key: const ValueKey('support_phone_row'),
                  icon: Icons.phone_in_talk_rounded,
                  title: 'Điện thoại (chạm để gọi)',
                  value: kSupportPhoneDisplay,
                  trailingIcon: Icons.call_rounded,
                  trailingLabel: 'Gọi ngay',
                  highlightTrailing: true,
                  onTap: _dialSupportPhone,
                  onLongPress: () =>
                      _copyText(kSupportPhoneDisplay, 'số điện thoại'),
                ),
                const Divider(height: 20),
                const _ContactRow(
                  icon: Icons.schedule_rounded,
                  title: 'Thời gian phản hồi',
                  value: '8:00 - 22:00 hằng ngày',
                ),
              ],
            ),
          );

          final feedbackCard = AppCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.rate_review_outlined,
                      color: AppTheme.primary,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Gửi yêu cầu / Góp ý & Đánh giá',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'Bấm gửi là yêu cầu sẽ được chuyển thẳng tới $kSupportEmail ngay trong ứng dụng, không cần mở Gmail thủ công.',
                  style: TextStyle(
                    fontSize: 12.5,
                    height: 1.4,
                    color: textSecondary,
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  'Chủ đề yêu cầu',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: textSecondary,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final cat in _categories)
                      ChoiceChip(
                        label: Text(cat),
                        selected: _category == cat,
                        selectedColor: AppTheme.tintOf(
                          context,
                          AppTheme.lightGreen,
                          AppTheme.primary,
                        ),
                        onSelected: _isSending
                            ? null
                            : (_) => setState(() => _category = cat),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 4,
                  children: [
                    Text(
                      'Mức độ hài lòng:',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: textSecondary,
                      ),
                    ),
                    const SizedBox(width: 4),
                    for (var star = 1; star <= 5; star++)
                      GestureDetector(
                        onTap: _isSending
                            ? null
                            : () => setState(() => _rating = star),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 2),
                          child: Icon(
                            star <= _rating
                                ? Icons.star_rounded
                                : Icons.star_border_rounded,
                            color: star <= _rating
                                ? const Color(0xFFF59E0B)
                                : textSecondary,
                            size: 26,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: _subjectController,
                  enabled: !_isSending,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    labelText: 'Tiêu đề (tùy chọn)',
                    hintText: 'Ví dụ: Góp ý thêm món ăn miền Trung',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _messageController,
                  focusNode: _messageFocusNode,
                  enabled: !_isSending,
                  maxLines: 5,
                  minLines: 3,
                  textCapitalization: TextCapitalization.sentences,
                  onChanged: (_) {
                    if (_error != null || _successNotice != null) {
                      setState(() {
                        _error = null;
                        _successNotice = null;
                      });
                    }
                  },
                  decoration: const InputDecoration(
                    labelText: 'Nội dung góp ý / yêu cầu *',
                    hintText:
                        'Mô tả chi tiết lỗi bạn gặp hoặc tính năng bạn mong muốn...',
                    alignLabelWithHint: true,
                  ),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    _error!,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppTheme.danger,
                    ),
                  ),
                ],
                if (_successNotice != null) ...[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppTheme.primary.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.mark_email_read_rounded,
                          size: 18,
                          color: AppTheme.primary,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _successNotice!,
                            style: TextStyle(
                              fontSize: 12,
                              color: textPrimary,
                              height: 1.35,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppTheme.primary,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: _isSending ? null : _sendFeedbackDirectly,
                    icon: _isSending
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.send_rounded, size: 18),
                    label: Text(
                      _isSending ? 'Đang gửi trực tiếp...' : 'Gửi góp ý ngay',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
              ],
            ),
          );

          final faqAndVersionBlock = Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AppCard(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
                      child: Text(
                        'Câu hỏi thường gặp',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: textPrimary,
                        ),
                      ),
                    ),
                    const _FaqTile(
                      question: 'Tại sao đăng ký xong cần xác thực Gmail?',
                      answer:
                          'HealthFlow gửi liên kết kích hoạt tới hộp thư Gmail của bạn để đảm bảo tài khoản thật, giúp khôi phục mật khẩu và đồng bộ dữ liệu đám mây an toàn.',
                    ),
                    const Divider(height: 1, indent: 16, endIndent: 16),
                    const _FaqTile(
                      question: 'Dữ liệu có bị mất khi đổi điện thoại không?',
                      answer:
                          'Không. Chỉ cần bạn dùng tính năng Đồng bộ dữ liệu trong Cài đặt, khi đăng nhập lại trên máy mới và bấm Khôi phục dữ liệu, toàn bộ chỉ số sẽ được tải về.',
                    ),
                    const Divider(height: 1, indent: 16, endIndent: 16),
                    const _FaqTile(
                      question: 'Làm sao đo nhịp tim bằng camera chính xác?',
                      answer:
                          'Đặt nhẹ đầu ngón tay che kín camera sau và đèn flash trong 30 giây, giữ tay yên và tránh ánh sáng gắt chiếu trực tiếp.',
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              AppCard(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Material(
                  type: MaterialType.transparency,
                  child: ListTile(
                    leading: const CircleAvatar(
                      backgroundColor: Color(0xFFE0F2FE),
                      child: Icon(Icons.groups_rounded, color: Color(0xFF0284C7)),
                    ),
                    title: Text(
                      'Đội ngũ phát triển & HUIT Calisthenics',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                        color: textPrimary,
                      ),
                    ),
                    subtitle: Text(
                      'Thông tin 4 tác giả đồ án & CLB quản lý dự án',
                      style: TextStyle(fontSize: 12, color: textSecondary),
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const AboutTeamScreen(),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Center(
                child: Text(
                  'HealthFlow phiên bản $kHealthFlowVersion',
                  style: TextStyle(
                    fontSize: 12,
                    color: textSecondary,
                  ),
                ),
              ),
            ],
          );

          return Scaffold(
            backgroundColor: AppTheme.backgroundOf(context),
            appBar: isLandscape
                ? null
                : AppBar(
                    leading: IconButton(
                      onPressed: () => Navigator.of(context).maybePop(),
                      icon: const Icon(
                        Icons.arrow_back_ios_new_rounded,
                        size: 20,
                      ),
                      tooltip: 'Quay lại',
                    ),
                    title: const Text(
                      'Trợ giúp & hỗ trợ',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
            body: isLandscape
                ? SafeArea(
                    child: AdaptiveTwoPane(
                      leftFlex: 5,
                      rightFlex: 6,
                      left: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const InlineLandscapeHeader(title: 'Trợ giúp & hỗ trợ'),
                          contactCard,
                          const SizedBox(height: 16),
                          faqAndVersionBlock,
                        ],
                      ),
                      right: feedbackCard,
                    ),
                  )
                : ListView(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
                    children: [
                      contactCard,
                      const SizedBox(height: 18),
                      feedbackCard,
                      const SizedBox(height: 18),
                      faqAndVersionBlock,
                    ],
                  ),
          );
        },
      ),
    );
  }
}

class _ContactRow extends StatelessWidget {
  const _ContactRow({
    super.key,
    required this.icon,
    required this.title,
    required this.value,
    this.trailingIcon,
    this.trailingLabel,
    this.highlightTrailing = false,
    this.onTap,
    this.onLongPress,
  });

  final IconData icon;
  final String title;
  final String value;
  final IconData? trailingIcon;
  final String? trailingLabel;
  final bool highlightTrailing;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final textPrimary = AppTheme.textPrimaryOf(context);
    final textSecondary = AppTheme.textSecondaryOf(context);

    return InkWell(
      onTap: onTap,
      onLongPress: onLongPress,
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: AppTheme.tintOf(
                  context,
                  AppTheme.lightGreen,
                  AppTheme.primary,
                ),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, size: 19, color: AppTheme.primary),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(fontSize: 11.5, color: textSecondary),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    value,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: textPrimary,
                    ),
                  ),
                ],
              ),
            ),
            if (trailingLabel != null)
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: highlightTrailing
                      ? AppTheme.primary.withValues(alpha: 0.14)
                      : AppTheme.backgroundOf(context),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (trailingIcon != null) ...[
                      Icon(
                        trailingIcon,
                        size: 13.5,
                        color: highlightTrailing
                            ? AppTheme.primary
                            : textSecondary,
                      ),
                      const SizedBox(width: 4),
                    ],
                    Text(
                      trailingLabel!,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: highlightTrailing
                            ? AppTheme.primary
                            : textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _FaqTile extends StatelessWidget {
  const _FaqTile({required this.question, required this.answer});

  final String question;
  final String answer;

  @override
  Widget build(BuildContext context) {
    return ExpansionTile(
      shape: const Border(),
      collapsedShape: const Border(),
      tilePadding: const EdgeInsets.symmetric(horizontal: 16),
      childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      title: Text(
        question,
        style: TextStyle(
          fontSize: 13.5,
          fontWeight: FontWeight.w600,
          color: AppTheme.textPrimaryOf(context),
        ),
      ),
      children: [
        Text(
          answer,
          style: TextStyle(
            fontSize: 12.5,
            height: 1.45,
            color: AppTheme.textSecondaryOf(context),
          ),
        ),
      ],
    );
  }
}
