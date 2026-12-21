import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/audio_service.dart';
import '../theme/app_theme.dart';
import '../widgets/adaptive_layout.dart';
import '../widgets/app_card.dart';
import 'about_team_screen.dart';
import 'help_support_screen.dart';

/// Màn hình Thông tin ứng dụng HealthFlow gồm 2 tab:
/// 1. Giới thiệu chi tiết về ứng dụng và các tính năng cốt lõi.
/// 2. Hướng dẫn sử dụng ứng dụng theo từng khu vực.
/// Có liên kết chuyển trực tiếp sang [AboutTeamScreen] (Thông tin nhà sáng lập).
class AboutAppScreen extends StatefulWidget {
  const AboutAppScreen({
    super.key,
    this.initialTab = 0,
    this.openedFromTeam = false,
  });

  final int initialTab;
  final bool openedFromTeam;

  @override
  State<AboutAppScreen> createState() => _AboutAppScreenState();
}

class _AboutAppScreenState extends State<AboutAppScreen> {
  late int _activeTab = widget.initialTab.clamp(0, 1);

  void _openFoundersScreen() {
    AudioService().playTap();
    if (widget.openedFromTeam) {
      Navigator.of(context).pop();
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const AboutTeamScreen(openedFromApp: true),
      ),
    );
  }

  Future<void> _openWebPortal() async {
    AudioService().playTap();
    final uri = Uri.parse(kHuitCalisthenicsWebUrl);
    final customLauncher = AboutTeamScreen.debugUrlLauncher;
    final launched = customLauncher != null
        ? await customLauncher(uri)
        : await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!launched && mounted) {
      await Clipboard.setData(
        const ClipboardData(text: kHuitCalisthenicsWebUrl),
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Đã sao chép đường dẫn trang web vào bộ nhớ tạm.'),
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final textPrimary = AppTheme.textPrimaryOf(context);
    final textSecondary = AppTheme.textSecondaryOf(context);
    final isLandscape = AdaptiveLayout.isLandscape(context);

    final heroBanner = Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF0E7490), Color(0xFF0284C7), Color(0xFF10B981)],
        ),
        boxShadow: AppTheme.softShadow(opacity: 0.14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: Image.asset(
                  'assets/images/core/logo.png',
                  width: 58,
                  height: 58,
                  cacheWidth: 160,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => Container(
                    width: 58,
                    height: 58,
                    color: Colors.white.withValues(alpha: 0.2),
                    child: const Icon(
                      Icons.favorite_rounded,
                      color: Colors.white,
                      size: 28,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'HealthFlow',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Phiên bản $kHealthFlowVersion',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Color(0xFFE0F2FE),
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Text(
            'Trợ lý sức khỏe, dinh dưỡng và tập luyện Calisthenics toàn diện — giúp bạn chủ động kiểm soát thể trạng, bữa ăn và lộ trình chinh phục kỹ năng mỗi ngày.',
            style: TextStyle(
              color: Colors.white,
              fontSize: 13,
              height: 1.45,
            ),
          ),
        ],
      ),
    );

    final crossLinkCard = AppCard(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Material(
        type: MaterialType.transparency,
        child: Column(
          children: [
            ListTile(
              key: const ValueKey('about_app_to_team_btn'),
              leading: CircleAvatar(
                backgroundColor: AppTheme.tintOf(
                  context,
                  const Color(0xFFE0F2FE),
                  const Color(0xFF0284C7),
                ),
                child: const Icon(
                  Icons.groups_rounded,
                  color: Color(0xFF0284C7),
                ),
              ),
              title: Text(
                'Thông tin nhà sáng lập',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 14.5,
                  color: textPrimary,
                ),
              ),
              subtitle: Text(
                'Đội ngũ sáng lập & CLB HUIT Calisthenics',
                style: TextStyle(fontSize: 12, color: textSecondary),
              ),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: _openFoundersScreen,
            ),
            const Divider(height: 1, indent: 64),
            ListTile(
              key: const ValueKey('about_app_web_portal_btn'),
              leading: CircleAvatar(
                backgroundColor: AppTheme.tintOf(
                  context,
                  const Color(0xFFECFDF5),
                  const Color(0xFF059669),
                ),
                child: const Icon(
                  Icons.public_rounded,
                  color: Color(0xFF059669),
                ),
              ),
              title: Text(
                'Trang Web HealthFlow',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 14.5,
                  color: textPrimary,
                ),
              ),
              subtitle: Text(
                'Giới thiệu dự án & tải phiên bản mới nhất',
                style: TextStyle(fontSize: 12, color: textSecondary),
              ),
              trailing: const Icon(Icons.open_in_new_rounded, size: 19),
              onTap: _openWebPortal,
            ),
          ],
        ),
      ),
    );

    final tabSelector = Row(
      children: [
        for (final entry in [
          (idx: 0, label: 'Giới thiệu'),
          (idx: 1, label: 'Hướng dẫn sử dụng'),
        ]) ...[
          if (entry.idx > 0) const SizedBox(width: 8),
          Expanded(
            child: GestureDetector(
              key: ValueKey('about_app_tab_${entry.idx}'),
              onTap: () => setState(() => _activeTab = entry.idx),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding:
                    const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: _activeTab == entry.idx
                      ? const Color(0xFF0284C7)
                      : AppTheme.surfaceOf(context),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: _activeTab == entry.idx
                        ? const Color(0xFF0284C7)
                        : AppTheme.borderColorOf(context),
                  ),
                ),
                child: Text(
                  entry.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: _activeTab == entry.idx ? Colors.white : textPrimary,
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );

    final tabBody = _activeTab == 0
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AppCard(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'HealthFlow dùng để làm gì?',
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.bold,
                        color: textPrimary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'HealthFlow hợp nhất 3 trụ cột quan trọng nhất của lối sống lành mạnh — Sức khỏe, Dinh dưỡng và Tập luyện — vào một trải nghiệm gọn nhẹ, hoạt động mượt cả khi không có mạng.',
                      style: TextStyle(
                        fontSize: 13,
                        color: textSecondary,
                        height: 1.5,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              const _FeatureInfoCard(
                icon: Icons.favorite_outline_rounded,
                color: Color(0xFFE11D48),
                title: 'Theo dõi Sức khỏe toàn diện',
                description:
                    'Ghi nhận cân nặng, BMI, huyết áp, đường huyết, giấc ngủ; đo nhịp tim bằng camera, đếm bước chân hằng ngày và xuất báo cáo PDF/CSV.',
              ),
              const SizedBox(height: 10),
              const _FeatureInfoCard(
                icon: Icons.fitness_center_rounded,
                color: Color(0xFF0284C7),
                title: 'Tập luyện Calisthenics & Street-Lifting',
                description:
                    'Phân chia rõ nhóm cơ và kỹ năng theo lộ trình 14 ngày mỗi bậc, kèm 5 chế độ bấm giờ tập và ước lượng calo tiêu hao theo thể trạng.',
              ),
              const SizedBox(height: 10),
              const _FeatureInfoCard(
                icon: Icons.restaurant_menu_rounded,
                color: Color(0xFF10B981),
                title: 'Quản lý Dinh dưỡng & Nước uống',
                description:
                    'Kho món ăn Việt phong phú, quét mã vạch sản phẩm, theo dõi chi tiết Calo & Macro (Đạm, Tinh bột, Béo, Đường, Xơ) cùng nhắc lịch uống nước/bữa ăn.',
              ),
              const SizedBox(height: 10),
              const _FeatureInfoCard(
                icon: Icons.cloud_done_outlined,
                color: Color(0xFF4F46E5),
                title: 'Lưu trữ an toàn & Đồng bộ đám mây',
                description:
                    'Mọi nhật ký, bài tập tự tạo và tiến độ kỹ năng được lưu ngay trên thiết bị kể cả khi không có mạng và hỗ trợ sao lưu khi đăng nhập.',
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppTheme.primary.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.info_outline_rounded,
                      size: 18,
                      color: AppTheme.primary,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Lưu ý: HealthFlow hỗ trợ theo dõi thể trạng và rèn luyện thể thao cá nhân, không thay thế cho chẩn đoán hay chỉ định y khoa từ bác sĩ.',
                        style: TextStyle(
                          fontSize: 12,
                          color: textSecondary,
                          height: 1.45,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          )
        : const Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _GuideStepCard(
                stepNumber: '1',
                color: Color(0xFF0284C7),
                title: 'Thiết lập hồ sơ & mục tiêu cá nhân',
                body:
                    'Vào tab Cài đặt → Thông tin cá nhân & Mục tiêu sức khỏe để cập nhật chiều cao, cân nặng hiện tại, cân nặng mục tiêu và lượng calo/ngày để ứng dụng tính toán chính xác.',
              ),
              SizedBox(height: 10),
              _GuideStepCard(
                stepNumber: '2',
                color: Color(0xFF10B981),
                title: 'Xem tổng quan nhanh tại Trang chủ',
                body:
                    'Theo dõi Điểm Sinh Lực (0–100), tiến độ calo nạp/đốt, lượng nước uống, thực hiện mini-quest hằng ngày và bấm thanh công cụ nhanh để cập nhật cân nặng hoặc đo nhịp tim tức thì.',
              ),
              SizedBox(height: 10),
              _GuideStepCard(
                stepNumber: '3',
                color: Color(0xFFE11D48),
                title: 'Ghi chỉ số & đo nhịp tim ở tab Sức khỏe',
                body:
                    'Bấm dấu (+) để thêm chỉ số huyết áp, đường huyết, giấc ngủ; dùng tính năng Đo nhịp tim Camera bằng cách đặt nhẹ đầu ngón tay che camera sau và đèn flash trong 30 giây.',
              ),
              SizedBox(height: 10),
              _GuideStepCard(
                stepNumber: '4',
                color: Color(0xFF4F46E5),
                title: 'Tập luyện theo lộ trình ở tab Tập luyện',
                body:
                    'Chọn Nhóm cơ (có thể chọn mức tạ đeo thêm +kg) hoặc cuộn xuống khu vực Kỹ năng (Skill Tĩnh, Skill Động, Bổ trợ) để tập theo lịch 14 ngày lên cấp. Dùng Bấm giờ tập cho EMOM, Tabata, AMRAP, Giữ tĩnh & Tháp Reps.',
              ),
              SizedBox(height: 10),
              _GuideStepCard(
                stepNumber: '5',
                color: Color(0xFFEA580C),
                title: 'Ghi bữa ăn, nước uống & bật nhắc nhở',
                body:
                    'Vào tab Dinh dưỡng để thêm món ăn theo bữa hoặc quét mã vạch, theo dõi lượng nước hằng ngày. Bật Nhắc nhở tập luyện và Nhắc ăn/uống nước để duy trì chuỗi Streak đều đặn.',
              ),
            ],
          );

    return LeaderThemeScope(
      child: Scaffold(
        backgroundColor: AppTheme.backgroundOf(context),
        appBar: isLandscape
            ? null
            : AppBar(
                title: const Text(
                  'Thông tin ứng dụng',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
        body: isLandscape
            ? SafeArea(
                child: AdaptiveTwoPane(
                  leftFlex: 5,
                  rightFlex: 6,
                  padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
                  left: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const InlineLandscapeHeader(
                        title: 'Thông tin ứng dụng',
                      ),
                      heroBanner,
                      const SizedBox(height: 14),
                      crossLinkCard,
                    ],
                  ),
                  right: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      tabSelector,
                      const SizedBox(height: 14),
                      tabBody,
                    ],
                  ),
                ),
              )
            : ListView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
                children: [
                  heroBanner,
                  const SizedBox(height: 14),
                  tabSelector,
                  const SizedBox(height: 14),
                  tabBody,
                  const SizedBox(height: 16),
                  crossLinkCard,
                ],
              ),
      ),
    );
  }
}

class _FeatureInfoCard extends StatelessWidget {
  const _FeatureInfoCard({
    required this.icon,
    required this.color,
    required this.title,
    required this.description,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String description;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: color, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.textPrimaryOf(context),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  description,
                  style: TextStyle(
                    fontSize: 12.5,
                    color: AppTheme.textSecondaryOf(context),
                    height: 1.45,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _GuideStepCard extends StatelessWidget {
  const _GuideStepCard({
    required this.stepNumber,
    required this.color,
    required this.title,
    required this.body,
  });

  final String stepNumber;
  final Color color;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: Text(
              stepNumber,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 14,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.textPrimaryOf(context),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  body,
                  style: TextStyle(
                    fontSize: 12.5,
                    color: AppTheme.textSecondaryOf(context),
                    height: 1.45,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
