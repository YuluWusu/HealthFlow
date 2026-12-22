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

/// PhiÃªn báº£n hiá»ƒn thá»‹ hiá»‡n táº¡i cá»§a á»©ng dá»¥ng (Ä‘á»“ng bá»™ vá»›i `pubspec.yaml`).
const String kHealthFlowVersion = '3.0.0';

/// Email nháº­n gÃ³p Ã½ / há»— trá»£ cá»§a nhÃ³m phÃ¡t triá»ƒn.
const String kSupportEmail = 'yuluwusu@gmail.com';

/// Sá»‘ Ä‘iá»‡n thoáº¡i há»— trá»£ trá»±c tiáº¿p.
const String kSupportPhoneDisplay = '+84 357 534 303';
const String kSupportPhoneTel = '+84357534303';

/// MÃ n hÃ¬nh Trá»£ giÃºp & Há»— trá»£ riÃªng:
/// - ThÃ´ng tin liÃªn há»‡ trá»±c tiáº¿p (báº¥m vÃ o sá»‘ Ä‘iá»‡n thoáº¡i má»Ÿ tháº³ng á»©ng dá»¥ng Gá»i Ä‘iá»‡n)
/// - Gá»­i yÃªu cáº§u / gÃ³p Ã½ / Ä‘Ã¡nh giÃ¡ trá»±c tiáº¿p ngay trong á»©ng dá»¥ng tá»›i [kSupportEmail]
///   mÃ  khÃ´ng cáº§n chuyá»ƒn sang á»©ng dá»¥ng Gmail Ä‘á»ƒ báº¥m gá»­i láº¡i láº§n hai
///   (Ä‘á»“ng thá»i lÆ°u báº£n sao lÃªn Cloud Firestore khi kháº£ dá»¥ng)
/// - CÃ¢u há»i thÆ°á»ng gáº·p (FAQ)
class HelpSupportScreen extends StatefulWidget {
  const HelpSupportScreen({super.key});

  /// TÃ¹y biáº¿n hÃ m má»Ÿ Ä‘Æ°á»ng dáº«n bÃªn ngoÃ i Ä‘á»ƒ phá»¥c vá»¥ kiá»ƒm thá»­ tá»± Ä‘á»™ng.
  static Future<bool> Function(Uri uri)? debugUrlLauncher;

  @override
  State<HelpSupportScreen> createState() => _HelpSupportScreenState();
}

class _HelpSupportScreenState extends State<HelpSupportScreen> {
  static const List<String> _categories = [
    'GÃ³p Ã½ tÃ­nh nÄƒng',
    'BÃ¡o lá»—i',
    'ÄÃ¡nh giÃ¡ á»©ng dá»¥ng',
    'Há»— trá»£ tÃ i khoáº£n',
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
        SnackBar(content: Text('ÄÃ£ sao chÃ©p $label: $value')),
      );
  }

  /// Báº¥m vÃ o dÃ²ng Äiá»‡n thoáº¡i -> má»Ÿ ngay á»©ng dá»¥ng Gá»i Ä‘iá»‡n cá»§a mÃ¡y trá» tá»›i sá»‘ há»— trá»£.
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
      await _copyText(kSupportPhoneDisplay, 'sá»‘ Ä‘iá»‡n thoáº¡i');
    }
  }

  /// Gá»­i gÃ³p Ã½ trá»±c tiáº¿p ngay trong á»©ng dá»¥ng (khÃ´ng má»Ÿ app Gmail bÃªn ngoÃ i).
  Future<void> _sendFeedbackDirectly() async {
    if (_isSending) return;
    final subjectInput = _subjectController.text.trim();
    final bodyInput = _messageController.text.trim();

    if (bodyInput.length < 10) {
      setState(() {
        _error = 'Vui lÃ²ng nháº­p ná»™i dung chi tiáº¿t tá»‘i thiá»ƒu 10 kÃ½ tá»±.';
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
    final senderName = user?.effectiveDisplayName ?? 'NgÆ°á»i dÃ¹ng HealthFlow';
    final senderEmail = user?.email ?? 'ChÆ°a Ä‘Äƒng nháº­p';
    final subject = subjectInput.isNotEmpty
        ? '[HealthFlow v$kHealthFlowVersion Â· $_category] $subjectInput'
        : '[HealthFlow v$kHealthFlowVersion Â· $_category] GÃ³p Ã½ tá»« $senderName';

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
          : 'ÄÃ£ ghi nháº­n yÃªu cáº§u há»— trá»£ cá»§a báº¡n lÃªn há»‡ thá»‘ng Ä‘Ã¡m mÃ¢y HealthFlow!';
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
                  'LiÃªn há»‡ trá»±c tiáº¿p',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: textPrimary,
                  ),
                ),
                const SizedBox(height: 12),
                _ContactRow(
                  icon: Icons.mail_outline_rounded,
                  title: 'Gmail há»— trá»£',
                  value: kSupportEmail,
                  trailingIcon: Icons.edit_note_rounded,
                  trailingLabel: 'Soáº¡n dÆ°á»›i Ä‘Ã¢y',
                  onTap: () {
                    AudioService().playTap();
                    _messageFocusNode.requestFocus();
                  },
                  onLongPress: () => _copyText(kSupportEmail, 'email há»— trá»£'),
                ),
                const Divider(height: 20),
                _ContactRow(
                  key: const ValueKey('support_phone_row'),
                  icon: Icons.phone_in_talk_rounded,
                  title: 'Äiá»‡n thoáº¡i (cháº¡m Ä‘á»ƒ gá»i)',
                  value: kSupportPhoneDisplay,
                  trailingIcon: Icons.call_rounded,
                  trailingLabel: 'Gá»i ngay',
                  highlightTrailing: true,
                  onTap: _dialSupportPhone,
                  onLongPress: () =>
                      _copyText(kSupportPhoneDisplay, 'sá»‘ Ä‘iá»‡n thoáº¡i'),
                ),
                const Divider(height: 20),
                const _ContactRow(
                  icon: Icons.schedule_rounded,
                  title: 'Thá»i gian pháº£n há»“i',
                  value: '8:00 - 22:00 háº±ng ngÃ y',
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
                        'Gá»­i yÃªu cáº§u / GÃ³p Ã½ & ÄÃ¡nh giÃ¡',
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
                  'Báº¥m gá»­i lÃ  yÃªu cáº§u sáº½ Ä‘Æ°á»£c chuyá»ƒn tháº³ng tá»›i $kSupportEmail ngay trong á»©ng dá»¥ng, khÃ´ng cáº§n má»Ÿ Gmail thá»§ cÃ´ng.',
                  style: TextStyle(
                    fontSize: 12.5,
                    height: 1.4,
                    color: textSecondary,
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  'Chá»§ Ä‘á» yÃªu cáº§u',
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
                      'Má»©c Ä‘á»™ hÃ i lÃ²ng:',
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
                    labelText: 'TiÃªu Ä‘á» (tÃ¹y chá»n)',
                    hintText: 'VÃ­ dá»¥: GÃ³p Ã½ thÃªm mÃ³n Äƒn miá»n Trung',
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
                    labelText: 'Ná»™i dung gÃ³p Ã½ / yÃªu cáº§u *',
                    hintText:
                        'MÃ´ táº£ chi tiáº¿t lá»—i báº¡n gáº·p hoáº·c tÃ­nh nÄƒng báº¡n mong muá»‘n...',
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
                      _isSending ? 'Äang gá»­i trá»±c tiáº¿p...' : 'Gá»­i gÃ³p Ã½ ngay',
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
                        'CÃ¢u há»i thÆ°á»ng gáº·p',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: textPrimary,
                        ),
                      ),
                    ),
                    const _FaqTile(
                      question: 'Táº¡i sao Ä‘Äƒng kÃ½ xong cáº§n xÃ¡c thá»±c Gmail?',
                      answer:
                          'HealthFlow gá»­i liÃªn káº¿t kÃ­ch hoáº¡t tá»›i há»™p thÆ° Gmail cá»§a báº¡n Ä‘á»ƒ Ä‘áº£m báº£o tÃ i khoáº£n tháº­t, giÃºp khÃ´i phá»¥c máº­t kháº©u vÃ  Ä‘á»“ng bá»™ dá»¯ liá»‡u Ä‘Ã¡m mÃ¢y an toÃ n.',
                    ),
                    const Divider(height: 1, indent: 16, endIndent: 16),
                    const _FaqTile(
                      question: 'Dá»¯ liá»‡u cÃ³ bá»‹ máº¥t khi Ä‘á»•i Ä‘iá»‡n thoáº¡i khÃ´ng?',
                      answer:
                          'KhÃ´ng. Chá»‰ cáº§n báº¡n dÃ¹ng tÃ­nh nÄƒng Äá»“ng bá»™ dá»¯ liá»‡u trong CÃ i Ä‘áº·t, khi Ä‘Äƒng nháº­p láº¡i trÃªn mÃ¡y má»›i vÃ  báº¥m KhÃ´i phá»¥c dá»¯ liá»‡u, toÃ n bá»™ chá»‰ sá»‘ sáº½ Ä‘Æ°á»£c táº£i vá».',
                    ),
                    const Divider(height: 1, indent: 16, endIndent: 16),
                    const _FaqTile(
                      question: 'LÃ m sao Ä‘o nhá»‹p tim báº±ng camera chÃ­nh xÃ¡c?',
                      answer:
                          'Äáº·t nháº¹ Ä‘áº§u ngÃ³n tay che kÃ­n camera sau vÃ  Ä‘Ã¨n flash trong 30 giÃ¢y, giá»¯ tay yÃªn vÃ  trÃ¡nh Ã¡nh sÃ¡ng gáº¯t chiáº¿u trá»±c tiáº¿p.',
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
                      'ThÃ´ng tin nhÃ  sÃ¡ng láº­p',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                        color: textPrimary,
                      ),
                    ),
                    subtitle: Text(
                      'Äá»™i ngÅ© sÃ¡ng láº­p & CLB HUIT Calisthenics',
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
                  'HealthFlow phiÃªn báº£n $kHealthFlowVersion',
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
                      tooltip: 'Quay láº¡i',
                    ),
                    title: const Text(
                      'Trá»£ giÃºp & há»— trá»£',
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
                          const InlineLandscapeHeader(title: 'Trá»£ giÃºp & há»— trá»£'),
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
