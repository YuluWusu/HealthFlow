import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../design_system/design_system.dart';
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
        gradient: HFColors.emeraldHeroGradient,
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
            'Ứng dụng đồng hành sức khỏe, dinh dưỡng và tập luyện — kết nối liền mạch thể trạng, bữa ăn và lộ trình rèn luyện mỗi ngày.',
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
                  HFColors.mint,
                  HFColors.primary,
                ),
                child: Icon(
                  Icons.groups_rounded,
                  color: HFColors.primaryOf(context),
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
                      ? HFColors.primary
                      : AppTheme.surfaceOf(context),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: _activeTab == entry.idx
                        ? HFColors.primary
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
                title: 'Theo dõi Sức khỏe tùy chỉnh',
                description:
                    'Vòng tròn theo dõi tiến độ nhập và trạng thái ổn định của từng chỉ số bạn chọn (cân nặng, BMI, huyết áp, nhịp tim, đường huyết, giấc ngủ), kèm lịch nhắc đo và báo cáo.',
              ),
              const SizedBox(height: 10),
              const _FeatureInfoCard(
                icon: Icons.fitness_center_rounded,
                color: HFColors.primary,
                title: 'Tập luyện & Camera hỗ trợ',
                description:
                    'Lộ trình rèn luyện theo nhóm cơ và kỹ năng, đồng hồ bấm giờ tập đa chế độ, camera đếm nhịp nhắc giọng nói và biểu đồ tiến độ theo tuần/tháng.',
              ),
              const SizedBox(height: 10),
              const _FeatureInfoCard(
                icon: Icons.restaurant_menu_rounded,
                color: Color(0xFF10B981),
                title: 'Quản lý Dinh dưỡng & Thực đơn',
                description:
                    'Nhật ký 4 bữa ăn, tìm kiếm món Việt & thực phẩm quốc tế, quét mã vạch, chụp ảnh món ăn, ghép nguyên liệu tự nấu và nhắc uống nước hằng ngày.',
              ),
              const SizedBox(height: 10),
              const _FeatureInfoCard(
                icon: Icons.sync_rounded,
                color: HFColors.teal,
                title: 'Tự động thích ứng theo thể trạng',
                description:
                    'Mục tiêu calo, macro và nước uống tự động điều chỉnh khi cân nặng, chiều cao hoặc nhu cầu tập luyện của bạn thay đổi — đồng thời lưu trữ an toàn trên thiết bị.',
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
                color: HFColors.primary,
                title: 'Thiết lập hồ sơ & mục tiêu cá nhân',
                body:
                    'Vào tab Cài đặt để cập nhật chiều cao, cân nặng, ngày sinh và nhu cầu luyện tập. Ứng dụng sẽ tự động tính toán lượng calo và nước phù hợp cho riêng bạn.',
              ),
              SizedBox(height: 10),
              _GuideStepCard(
                stepNumber: '2',
                color: HFColors.emeraldBright,
                title: 'Theo dõi bức tranh cơ thể tại Trang chủ',
                body:
                    'Quan sát mô hình cơ thể, vòng tròn calo nạp vào, macro, vận động và nước uống trong ngày. Dùng cụm nút tròn thao tác nhanh để ghi nhận tức thì.',
              ),
              SizedBox(height: 10),
              _GuideStepCard(
                stepNumber: '3',
                color: Color(0xFFE11D48),
                title: 'Vòng tròn chỉ số & Lịch đo ở tab Sức khỏe',
                body:
                    'Bấm "Tùy chỉnh" trên vòng tròn để chọn các chỉ số muốn theo dõi. Chạm vào chỉ số còn thiếu hoặc cần chú ý để ghi nhanh, đo nhịp tim qua camera hoặc xem biểu đồ.',
              ),
              SizedBox(height: 10),
              _GuideStepCard(
                stepNumber: '4',
                color: HFColors.teal,
                title: 'Rèn luyện theo lộ trình ở tab Tập luyện',
                body:
                    'Chọn bài tập theo Nhóm cơ hoặc Kỹ năng, bật đồng hồ bấm giờ tập luyện, mở camera hỗ trợ đếm nhịp và xem biểu đồ hiệu suất ở tab Báo cáo.',
              ),
              SizedBox(height: 10),
              _GuideStepCard(
                stepNumber: '5',
                color: Color(0xFFEA580C),
                title: 'Ghi bữa ăn, nước uống & bật nhắc nhở',
                body:
                    'Vào tab Dinh dưỡng để thêm món ăn, quét mã vạch hoặc chụp ảnh bữa ăn; chuyển sang tab Thực đơn để ghép nguyên liệu tự nấu và gợi ý món cân bằng.',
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
