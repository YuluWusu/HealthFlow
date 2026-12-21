import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/audio_service.dart';
import '../theme/app_theme.dart';
import '../widgets/adaptive_layout.dart';
import '../widgets/app_card.dart';
import 'about_app_screen.dart';

/// Các đường dẫn chính thức của CLB HUIT Calisthenics & Nhà sáng lập.
const String kHuitCalisthenicsWebUrl = 'https://yuluwusu.github.io/HealthFlow/';
const String kClubFanpageUrl = 'https://www.facebook.com/ClubHuitCalisthenics';
const String kLeaderProfileUrl =
    'https://www.facebook.com/philong.hoangxuan.54/';

class ProjectMember {
  const ProjectMember({
    required this.name,
    required this.role,
    this.isLeader = false,
    this.profileUrl,
  });

  final String name;
  final String role;
  final bool isLeader;
  final String? profileUrl;
}

const List<ProjectMember> kProjectMembers = [
  ProjectMember(
    name: 'Hoàng Xuân Phi Long',
    role: 'Trưởng dự án',
    isLeader: true,
    profileUrl: kLeaderProfileUrl,
  ),
  ProjectMember(
    name: 'Huỳnh Công Tạo',
    role: 'Thành viên',
  ),
  ProjectMember(
    name: 'Nguyễn Đăng Khoa',
    role: 'Thành viên',
  ),
  ProjectMember(
    name: 'Võ Trí Thức',
    role: 'Thành viên',
  ),
  ProjectMember(
    name: 'Tô Hồng Vũ',
    role: 'Thành viên',
  ),
  ProjectMember(
    name: 'Dương Công Định',
    role: 'Thành viên',
  ),
  ProjectMember(
    name: 'Nguyễn Phạm Ngọc Tiên',
    role: 'Thành viên',
  ),
];

/// Màn hình Thông tin nhà sáng lập & CLB HUIT Calisthenics.
///
/// Toàn bộ hình ảnh (Logo CLB, Ảnh Nhóm trưởng, Ảnh tập thể Team) được nạp cố
/// định từ `assets/images/team/`.
class AboutTeamScreen extends StatefulWidget {
  const AboutTeamScreen({
    super.key,
    this.openedFromApp = false,
  });

  final bool openedFromApp;

  /// Hook phục vụ widget test khi kiểm tra mở đường dẫn bên ngoài.
  static Future<bool> Function(Uri uri)? debugUrlLauncher;

  @override
  State<AboutTeamScreen> createState() => _AboutTeamScreenState();
}

class _AboutTeamScreenState extends State<AboutTeamScreen> {
  int _activeTab = 0; // 0: Nhà sáng lập | 1: CLB & Hình ảnh | 2: Liên kết

  void _openAboutAppScreen() {
    AudioService().playTap();
    if (widget.openedFromApp) {
      Navigator.of(context).pop();
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const AboutAppScreen(openedFromTeam: true),
      ),
    );
  }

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
            content: Text('Đã sao chép đường dẫn vào bộ nhớ tạm.'),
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
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _StaticAvatarImage(
                size: 62,
                assetPath: 'assets/images/team/huit_calisthenics_logo.png',
              ),
              SizedBox(width: 14),
              Expanded(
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
                      'HealthFlow',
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
          SizedBox(height: 12),
          Text(
            'Được sáng lập bởi đội ngũ 7 thành viên HUIT và trực tiếp vận hành, phát triển chuyên môn bởi CLB HUIT Calisthenics.',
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
        child: ListTile(
          key: const ValueKey('about_team_to_app_btn'),
          leading: CircleAvatar(
            backgroundColor: AppTheme.tintOf(
              context,
              const Color(0xFFECFDF5),
              const Color(0xFF059669),
            ),
            child: const Icon(Icons.info_outline_rounded, color: Color(0xFF059669)),
          ),
          title: Text(
            'Thông tin ứng dụng',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 14.5,
              color: textPrimary,
            ),
          ),
          subtitle: Text(
            'Giới thiệu tính năng & hướng dẫn sử dụng',
            style: TextStyle(fontSize: 12, color: textSecondary),
          ),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: _openAboutAppScreen,
        ),
      ),
    );

    final tabSelector = Row(
      children: [
        for (final entry in [
          (idx: 0, label: 'Nhà sáng lập'),
          (idx: 1, label: 'CLB & Hình ảnh'),
          (idx: 2, label: 'Liên kết'),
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
                      ? AppTheme.tintOf(
                          context,
                          const Color(0xFFF0F9FF),
                          const Color(0xFF0284C7),
                        )
                      : AppTheme.surfaceOf(context),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: member.isLeader
                        ? const Color(0xFF0284C7).withValues(alpha: 0.35)
                        : AppTheme.borderColorOf(context),
                  ),
                  boxShadow: AppTheme.softShadow(opacity: 0.04),
                ),
                child: Row(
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
                          const SizedBox(height: 3),
                          Text(
                            member.role,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: member.isLeader
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                              color: member.isLeader
                                  ? const Color(0xFF0284C7)
                                  : textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (member.profileUrl != null)
                      IconButton(
                        key: const ValueKey('leader_card_link_btn'),
                        tooltip: 'Trang cá nhân Hoàng Xuân Phi Long',
                        onPressed: () => _openWebUrl(member.profileUrl!),
                        icon: const Icon(
                          Icons.open_in_new_rounded,
                          color: Color(0xFF0284C7),
                          size: 20,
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
            SizedBox(height: 12),
            _StaticPhotoCard(
              title: 'Nhóm trưởng & Chủ nhiệm CLB',
              subtitle: 'Hoàng Xuân Phi Long · Định hướng & Điều hành',
              assetPath: 'assets/images/team/leader.png',
              aspectRatio: 3 / 4,
              alignment: Alignment.topCenter,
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
                          'Kết nối với HUIT Calisthenics',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                            color: textPrimary,
                          ),
                        ),
                        Text(
                          'Trang giới thiệu, Fanpage CLB & trang cá nhân nhóm trưởng',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            color: textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  key: const ValueKey('open_web_portal_btn'),
                  onPressed: () => _openWebUrl(kHuitCalisthenicsWebUrl),
                  icon: const Icon(Icons.public_rounded, size: 19),
                  label: const Text('Trang web HealthFlow'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0284C7),
                    foregroundColor: Colors.white,
                    minimumSize: const Size.fromHeight(44),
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
                  key: const ValueKey('open_club_fanpage_btn'),
                  onPressed: () => _openWebUrl(kClubFanpageUrl),
                  icon: const Icon(Icons.facebook_rounded, size: 19),
                  label: const Text('Fanpage CLB HUIT Calisthenics'),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(44),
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
                  key: const ValueKey('open_leader_profile_btn'),
                  onPressed: () => _openWebUrl(kLeaderProfileUrl),
                  icon: const Icon(Icons.person_outline_rounded, size: 19),
                  label: const Text('Hoàng Xuân Phi Long (Liên hệ)'),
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
                  'Thông tin nhà sáng lập',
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
                        title: 'Thông tin nhà sáng lập',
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
        alignment: Alignment.topCenter,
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
    this.alignment = Alignment.center,
  });

  final String title;
  final String subtitle;
  final String assetPath;
  final double aspectRatio;
  final Alignment alignment;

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
                alignment: alignment,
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
