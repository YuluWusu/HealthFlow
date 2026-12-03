import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/audio_service.dart';
import '../theme/app_theme.dart';
import '../widgets/adaptive_layout.dart';
import '../widgets/app_card.dart';

/// Đường dẫn trang web chính thức giới thiệu đội ngũ & CLB HUIT Calisthenics.
const String kHuitCalisthenicsWebUrl = 'https://yuluwusu.github.io/HealthFlow/';
const String kGithubRepoUrl = 'https://github.com/YuluWusu/HealthFlow';

class ProjectMember {
  const ProjectMember({
    required this.name,
    required this.role,
    required this.contribution,
    this.isLeader = false,
  });

  final String name;
  final String role;
  final String contribution;
  final bool isLeader;
}

const List<ProjectMember> kProjectMembers = [
  ProjectMember(
    name: 'Hoàng Xuân Phi Long (YuluWusu)',
    role: 'Nhóm trưởng · Chủ nhiệm CLB HUIT Calisthenics',
    contribution:
        'Kiến trúc hệ thống SQLite/Firestore offline-first, định hướng chuyên môn Calisthenics (Skill Tĩnh & Động 14 ngày/level), công thức Calo ACSM và vận hành CLB HUIT Calisthenics.',
    isLeader: true,
  ),
  ProjectMember(
    name: 'Huỳnh Công Tạo',
    role: 'Thành viên phát triển',
    contribution:
        'Phân hệ Tập luyện nền tảng, thống kê nhật ký tập luyện, biểu đồ tiến độ và xuất báo cáo PDF/CSV.',
  ),
  ProjectMember(
    name: 'Nguyễn Đăng Khoa',
    role: 'Thành viên phát triển',
    contribution:
        'Phân hệ Sức khỏe, đo nhịp tim qua Camera PPG, đếm bước chân thời gian thực và theo dõi chỉ số cơ thể.',
  ),
  ProjectMember(
    name: 'Võ Trí Thức',
    role: 'Thành viên phát triển',
    contribution:
        'Phân hệ Dinh dưỡng, kho dữ liệu món ăn Việt Nam, quét mã vạch sản phẩm và theo dõi Macro hằng ngày.',
  ),
];

/// Màn hình giới thiệu & tri ân 4 thành viên sáng lập cùng CLB HUIT Calisthenics.
///
/// Toàn bộ hình ảnh (Logo CLB, Ảnh Nhóm trưởng, Ảnh tập thể Team) được nạp cố
/// định từ `assets/images/team/` để đảm bảo tính nhất quán khi phát hành.
class AboutTeamScreen extends StatefulWidget {
  const AboutTeamScreen({super.key});

  /// Hook phục vụ widget test khi kiểm tra mở đường dẫn web.
  static Future<bool> Function(Uri uri)? debugUrlLauncher;

  @override
  State<AboutTeamScreen> createState() => _AboutTeamScreenState();
}

class _AboutTeamScreenState extends State<AboutTeamScreen> {
  int _activeTab = 0; // 0: Đội ngũ | 1: CLB HUIT Calisthenics | 2: Trang Web

  Future<void> _openWebUrl(String url) async {
    AudioService().playTap();
    final uri = Uri.parse(url);
    final customLauncher = AboutTeamScreen.debugUrlLauncher;
    final launched = customLauncher != null
        ? await customLauncher(uri)
        : await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!launched && mounted) {
      await Clipboard.setData(ClipboardData(text: url));
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Đã sao chép địa chỉ trang web vào bộ nhớ tạm.'),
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
          colors: [Color(0xFF0F172A), Color(0xFF0369A1), Color(0xFF0D9488)],
        ),
        boxShadow: AppTheme.softShadow(opacity: 0.14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const _StaticAvatarImage(
                size: 62,
                assetPath: 'assets/images/team/huit_calisthenics_logo.png',
              ),
              const SizedBox(width: 14),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'CLB HUIT CALISTHENICS',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Color(0xFF7DD3FC),
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.7,
                      ),
                    ),
                    SizedBox(height: 3),
                    Text(
                      'HealthFlow × HUIT Calisthenics',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Text(
            'Ứng dụng chăm sóc sức khỏe, dinh dưỡng & tập luyện Calisthenics được sáng lập bởi đội ngũ 4 thành viên HUIT và vận hành bởi CLB HUIT Calisthenics.',
            style: TextStyle(
              color: Colors.white,
              fontSize: 13,
              height: 1.45,
            ),
          ),
        ],
      ),
    );

    final tabSelector = Row(
      children: [
        for (final entry in [
          (idx: 0, label: 'Đội ngũ (4)'),
          (idx: 1, label: 'CLB & Hình ảnh'),
          (idx: 2, label: 'Trang Web'),
        ]) ...[
          if (entry.idx > 0) const SizedBox(width: 8),
          Expanded(
            child: GestureDetector(
              key: ValueKey('about_team_tab_${entry.idx}'),
              onTap: () => setState(() => _activeTab = entry.idx),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: _activeTab == entry.idx
                      ? const Color(0xFF0284C7)
                      : Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: _activeTab == entry.idx
                        ? const Color(0xFF0284C7)
                        : Colors.black.withValues(alpha: 0.08),
                  ),
                ),
                child: Text(
                  entry.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.bold,
                    color:
                        _activeTab == entry.idx ? Colors.white : textPrimary,
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );

    final tabBody = switch (_activeTab) {
      0 => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final member in kProjectMembers)
              Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: member.isLeader
                      ? const Color(0xFFF0F9FF)
                      : AppTheme.surfaceOf(context),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: member.isLeader
                        ? const Color(0xFF0284C7).withValues(alpha: 0.35)
                        : Colors.black.withValues(alpha: 0.06),
                  ),
                  boxShadow: AppTheme.softShadow(opacity: 0.04),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (member.isLeader)
                      const _StaticAvatarImage(
                        size: 50,
                        assetPath: 'assets/images/team/leader.png',
                      )
                    else
                      Container(
                        width: 46,
                        height: 46,
                        decoration: BoxDecoration(
                          color: AppTheme.primary.withValues(alpha: 0.12),
                          shape: BoxShape.circle,
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          member.name.substring(0, 1),
                          style: const TextStyle(
                            color: AppTheme.primary,
                            fontSize: 18,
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
                            member.name,
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                              color: textPrimary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            member.role,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF0284C7),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            member.contribution,
                            style: TextStyle(
                              fontSize: 12.5,
                              color: textSecondary,
                              height: 1.4,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      1 => const Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _StaticPhotoCard(
              title: 'Logo CLB HUIT Calisthenics',
              subtitle: 'Đơn vị quản lý & phát triển chuyên môn Calisthenics',
              assetPath: 'assets/images/team/huit_calisthenics_logo.png',
              aspectRatio: 16 / 9,
            ),
            SizedBox(height: 12),
            _StaticPhotoCard(
              title: 'Nhóm trưởng & Chủ nhiệm CLB',
              subtitle: 'Hoàng Xuân Phi Long · Định hướng & Điều hành',
              assetPath: 'assets/images/team/leader.png',
              aspectRatio: 16 / 9,
            ),
            SizedBox(height: 12),
            _StaticPhotoCard(
              title: 'Tập thể Team & CLB HUIT Calisthenics',
              subtitle: 'Cộng đồng Street Workout HUIT',
              assetPath: 'assets/images/team/team_calisthenics.png',
              aspectRatio: 16 / 9,
            ),
          ],
        ),
      _ => AppCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: const Color(0xFF0284C7).withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.language_rounded,
                      color: Color(0xFF0284C7),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Trang Web Chính Thức',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                            color: textPrimary,
                          ),
                        ),
                        const Text(
                          kHuitCalisthenicsWebUrl,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            color: Color(0xFF0284C7),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                'Khám phá thêm thông tin về đội ngũ phát triển HealthFlow, hệ sinh thái lộ trình Calisthenics và các hoạt động của CLB HUIT Calisthenics trên trang web chính thức.',
                style: TextStyle(
                  fontSize: 13,
                  color: textSecondary,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  key: const ValueKey('open_huit_web_btn'),
                  onPressed: () => _openWebUrl(kHuitCalisthenicsWebUrl),
                  icon: const Icon(Icons.open_in_new_rounded, size: 18),
                  label: const Text(
                    'Mở Trang Web HUIT Calisthenics',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0284C7),
                    foregroundColor: Colors.white,
                    minimumSize: const Size.fromHeight(46),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () => _openWebUrl(kGithubRepoUrl),
                  icon: const Icon(Icons.code_rounded, size: 18),
                  label: const Text('Xem Kho Mã nguồn GitHub'),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(44),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
    };

    return LeaderThemeScope(
      child: Scaffold(
        backgroundColor: AppTheme.backgroundOf(context),
        appBar: isLandscape
            ? null
            : AppBar(
                title: const Text(
                  'Đội ngũ & HUIT Calisthenics',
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
                        title: 'Đội ngũ & HUIT Calisthenics',
                      ),
                      heroBanner,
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
                ],
              ),
      ),
    );
  }
}

class _StaticAvatarImage extends StatelessWidget {
  const _StaticAvatarImage({
    required this.size,
    required this.assetPath,
  });

  final double size;
  final String assetPath;

  @override
  Widget build(BuildContext context) {
    return ClipOval(
      child: Image.asset(
        assetPath,
        width: size,
        height: size,
        cacheWidth: 200,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => Container(
          width: size,
          height: size,
          color: const Color(0xFF0284C7),
          child: const Icon(Icons.groups_rounded, color: Colors.white),
        ),
      ),
    );
  }
}

class _StaticPhotoCard extends StatelessWidget {
  const _StaticPhotoCard({
    required this.title,
    required this.subtitle,
    required this.assetPath,
    required this.aspectRatio,
  });

  final String title;
  final String subtitle;
  final String assetPath;
  final double aspectRatio;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(12),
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
          const SizedBox(height: 2),
          Text(
            subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12,
              color: AppTheme.textSecondaryOf(context),
            ),
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: AspectRatio(
              aspectRatio: aspectRatio,
              child: Image.asset(
                assetPath,
                fit: BoxFit.cover,
                cacheWidth: 720,
                errorBuilder: (_, _, _) => Container(
                  color: const Color(0xFF0F172A),
                  alignment: Alignment.center,
                  child: const Icon(
                    Icons.groups_rounded,
                    color: Colors.white54,
                    size: 36,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
