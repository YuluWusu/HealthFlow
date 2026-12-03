import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/app_settings_store.dart';
import '../services/audio_service.dart';
import '../theme/app_theme.dart';
import '../widgets/adaptive_layout.dart';
import '../widgets/app_card.dart';

/// Đường dẫn trang web tĩnh tri ân đội ngũ sáng lập & CLB HUIT Calisthenics.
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
    role: 'Nhóm trưởng Đồ án · Chủ nhiệm CLB HUIT Calisthenics',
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

/// Màn hình giới thiệu & tri ân 4 sinh viên sáng lập cùng CLB HUIT Calisthenics.
///
/// Bao gồm 3 khung ảnh tùy chỉnh (Logo CLB, Ảnh Nhóm trưởng, Ảnh tập thể Team)
/// đọc từ `assets/images/team/` và cho phép thay ảnh trực tiếp trong máy hoặc mở
/// trang web tĩnh tương tác `docs/index.html`.
class AboutTeamScreen extends StatefulWidget {
  const AboutTeamScreen({super.key});

  /// Hook phục vụ widget test khi kiểm tra mở đường dẫn web.
  static Future<bool> Function(Uri uri)? debugUrlLauncher;

  @override
  State<AboutTeamScreen> createState() => _AboutTeamScreenState();
}

class _AboutTeamScreenState extends State<AboutTeamScreen> {
  static const String _keyLogoPath = 'huit_cali_logo_path';
  static const String _keyLeaderPath = 'huit_cali_leader_path';
  static const String _keyTeamPath = 'huit_cali_team_path';

  int _activeTab = 0; // 0: Đội ngũ 4 SV | 1: CLB HUIT Calisthenics | 2: Trang Web
  String? _customLogoPath;
  String? _customLeaderPath;
  String? _customTeamPath;

  @override
  void initState() {
    super.initState();
    _loadCustomImages();
  }

  Future<void> _loadCustomImages() async {
    final store = AppSettingsStore.instance;
    final logo = await store.getString(_keyLogoPath);
    final leader = await store.getString(_keyLeaderPath);
    final team = await store.getString(_keyTeamPath);
    if (!mounted) return;
    setState(() {
      _customLogoPath = _existingPathOrNull(logo);
      _customLeaderPath = _existingPathOrNull(leader);
      _customTeamPath = _existingPathOrNull(team);
    });
  }

  String? _existingPathOrNull(String? path) {
    if (path == null || path.isEmpty || kIsWeb) return null;
    return File(path).existsSync() ? path : null;
  }

  Future<void> _pickSlotImage(String settingKey, String label) async {
    AudioService().playTap();
    try {
      final picker = ImagePicker();
      final picked = await picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1200,
        imageQuality: 85,
      );
      if (picked == null || !mounted) return;
      await AppSettingsStore.instance.setString(settingKey, picked.path);
      if (!mounted) return;
      setState(() {
        if (settingKey == _keyLogoPath) _customLogoPath = picked.path;
        if (settingKey == _keyLeaderPath) _customLeaderPath = picked.path;
        if (settingKey == _keyTeamPath) _customTeamPath = picked.path;
      });
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text('Đã cập nhật $label thành công!')),
        );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text(
              'Thiết bị không mở được thư viện ảnh. Bạn có thể chép ảnh vào thư mục assets/images/team/.',
            ),
          ),
        );
    }
  }

  Future<void> _resetSlotImage(String settingKey) async {
    await AppSettingsStore.instance.setString(settingKey, '');
    if (!mounted) return;
    setState(() {
      if (settingKey == _keyLogoPath) _customLogoPath = null;
      if (settingKey == _keyLeaderPath) _customLeaderPath = null;
      if (settingKey == _keyTeamPath) _customTeamPath = null;
    });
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
              _EditablePhotoCircle(
                size: 62,
                assetPath: 'assets/images/team/huit_calisthenics_logo.png',
                customFilePath: _customLogoPath,
                onTapEdit: () =>
                    _pickSlotImage(_keyLogoPath, 'Logo HUIT Calisthenics'),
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
                      'Đồ án 4 Sinh viên HUIT',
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
            'Sản phẩm đồ án đạt 9.5/10 của 4 sinh viên Trường Đại học Công Thương TP.HCM (HUIT), hiện được quản lý và phát triển bởi CLB HUIT Calisthenics.',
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
          (idx: 1, label: 'Thư viện Ảnh'),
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
                      _EditablePhotoCircle(
                        size: 50,
                        assetPath: 'assets/images/team/leader.png',
                        customFilePath: _customLeaderPath,
                        onTapEdit: () =>
                            _pickSlotImage(_keyLeaderPath, 'Ảnh Nhóm trưởng'),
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
      1 => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _PhotoSlotCard(
              title: '1. Logo CLB HUIT Calisthenics',
              subtitle: 'assets/images/team/huit_calisthenics_logo.png',
              assetPath: 'assets/images/team/huit_calisthenics_logo.png',
              customFilePath: _customLogoPath,
              aspectRatio: 16 / 9,
              onPick: () =>
                  _pickSlotImage(_keyLogoPath, 'Logo HUIT Calisthenics'),
              onReset: _customLogoPath == null
                  ? null
                  : () => _resetSlotImage(_keyLogoPath),
            ),
            const SizedBox(height: 12),
            _PhotoSlotCard(
              title: '2. Ảnh Nhóm trưởng & Chủ nhiệm CLB',
              subtitle: 'assets/images/team/leader.png',
              assetPath: 'assets/images/team/leader.png',
              customFilePath: _customLeaderPath,
              aspectRatio: 16 / 9,
              onPick: () =>
                  _pickSlotImage(_keyLeaderPath, 'Ảnh Nhóm trưởng'),
              onReset: _customLeaderPath == null
                  ? null
                  : () => _resetSlotImage(_keyLeaderPath),
            ),
            const SizedBox(height: 12),
            _PhotoSlotCard(
              title: '3. Ảnh tập thể Team & CLB HUIT Calisthenics',
              subtitle: 'assets/images/team/team_calisthenics.png',
              assetPath: 'assets/images/team/team_calisthenics.png',
              customFilePath: _customTeamPath,
              aspectRatio: 16 / 9,
              onPick: () =>
                  _pickSlotImage(_keyTeamPath, 'Ảnh tập thể HUIT Calisthenics'),
              onReset: _customTeamPath == null
                  ? null
                  : () => _resetSlotImage(_keyTeamPath),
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
                          'Trang Web Tĩnh Tri ân & CLB',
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
                'Trang web tương tác đầy đủ thông tin 4 sinh viên sáng lập, CLB HUIT Calisthenics, khung gắn Logo/Ảnh nhóm trưởng/Ảnh team được đặt sẵn tại mã nguồn `docs/index.html` (hỗ trợ GitHub Pages).',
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

class _EditablePhotoCircle extends StatelessWidget {
  const _EditablePhotoCircle({
    required this.size,
    required this.assetPath,
    required this.customFilePath,
    required this.onTapEdit,
  });

  final double size;
  final String assetPath;
  final String? customFilePath;
  final VoidCallback onTapEdit;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTapEdit,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          ClipOval(
            child: customFilePath != null
                ? Image.file(
                    File(customFilePath!),
                    width: size,
                    height: size,
                    fit: BoxFit.cover,
                  )
                : Image.asset(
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
          ),
          Positioned(
            right: -2,
            bottom: -2,
            child: Container(
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
                border: Border.all(color: const Color(0xFF0284C7), width: 1.4),
              ),
              child: const Icon(
                Icons.camera_alt_rounded,
                size: 12,
                color: Color(0xFF0284C7),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PhotoSlotCard extends StatelessWidget {
  const _PhotoSlotCard({
    required this.title,
    required this.subtitle,
    required this.assetPath,
    required this.customFilePath,
    required this.aspectRatio,
    required this.onPick,
    this.onReset,
  });

  final String title;
  final String subtitle;
  final String assetPath;
  final String? customFilePath;
  final double aspectRatio;
  final VoidCallback onPick;
  final VoidCallback? onReset;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.textPrimaryOf(context),
                      ),
                    ),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        color: AppTheme.textSecondaryOf(context),
                      ),
                    ),
                  ],
                ),
              ),
              if (onReset != null)
                IconButton(
                  tooltip: 'Khôi phục ảnh mặc định',
                  onPressed: onReset,
                  icon: const Icon(Icons.restart_alt_rounded, size: 19),
                ),
              TextButton.icon(
                onPressed: onPick,
                icon: const Icon(Icons.photo_library_outlined, size: 16),
                label: const Text('Đổi ảnh'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: AspectRatio(
              aspectRatio: aspectRatio,
              child: customFilePath != null
                  ? Image.file(
                      File(customFilePath!),
                      fit: BoxFit.cover,
                    )
                  : Image.asset(
                      assetPath,
                      fit: BoxFit.cover,
                      cacheWidth: 640,
                      errorBuilder: (_, _, _) => Container(
                        color: const Color(0xFF0F172A),
                        alignment: Alignment.center,
                        child: const Icon(
                          Icons.add_photo_alternate_outlined,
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
