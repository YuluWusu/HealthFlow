import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../data/workout_repository.dart';
import '../../design_system/design_system.dart';
import '../../models/user.dart';
import '../../services/audio_service.dart';
import '../../services/workout_reminder_service.dart';
import '../../screens/custom_workout_screens.dart';
import '../../widgets/user_avatar.dart';

/// Hero Header Premium Emerald Glassmorphism cho màn hình Bài tập:
/// - Nền `workout_emerald_hero.jpg` phủ gradient Emerald–Mint có chiều sâu.
/// - Avatar người dùng đặt vừa khít giữa khung tròn kính mờ góc phải.
/// - Các nút kính mờ tròn góc phải (Kỷ lục, Thư viện động tác, Nhắc nhở).
/// - Thanh TabBar kính mờ (`Tổng quan` | `Báo cáo`) đồng bộ hệ thống.
class WorkoutHeroHeader extends StatelessWidget {
  const WorkoutHeroHeader({
    super.key,
    required this.workout,
    required this.user,
  });

  final WorkoutRepository workout;
  final User? user;

  @override
  Widget build(BuildContext context) {
    final isDark = HFColors.isDark(context);

    return ClipRRect(
      borderRadius: const BorderRadius.vertical(bottom: Radius.circular(30)),
      child: Stack(
        children: [
          // Lớp ảnh nền trang trí Emerald & Mint (có fallback gradient an toàn)
          Positioned.fill(
            child: Image.asset(
              'assets/images/exercise/workout_emerald_hero.jpg',
              fit: BoxFit.cover,
              cacheWidth: 960,
              errorBuilder: (_, _, _) => const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: HFColors.emeraldHeroGradient,
                ),
              ),
            ),
          ),
          // Lớp phủ gradient đồng bộ Light / Dark Mode
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: isDark
                      ? const [
                          Color(0xDA05281C),
                          Color(0xC9075A40),
                          Color(0xD60D6E59),
                        ]
                      : const [
                          Color(0xC8075A40),
                          Color(0xBA16865B),
                          Color(0xC438A995),
                        ],
                ),
              ),
            ),
          ),
          // Đốm sáng tròn mềm tạo chiều sâu
          Positioned(
            top: -36,
            right: -24,
            child: IgnorePointer(
              child: Container(
                width: 150,
                height: 150,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      Colors.white.withValues(alpha: 0.22),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            bottom: -44,
            left: -30,
            child: IgnorePointer(
              child: Container(
                width: 140,
                height: 140,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      HFColors.mint.withValues(alpha: 0.24),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
          ),
          // Nội dung chính trong SafeArea
          SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 16, 12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      // Cột tiêu đề & huy hiệu cấp bậc thực tế
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Text(
                              'Bài tập',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontFamily: HFTypography.fontFamily,
                                fontSize: 24,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                                letterSpacing: -0.4,
                                height: 1.15,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              'Rèn luyện hôm nay, khỏe mạnh ngày mai.',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontFamily: HFTypography.fontFamily,
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                                color: Colors.white.withValues(alpha: 0.88),
                              ),
                            ),
                            const SizedBox(height: 10),
                            ListenableBuilder(
                              listenable: workout,
                              builder: (context, _) {
                                final rank = workout.streetRank;
                                return Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.18),
                                    borderRadius: HFRadius.full,
                                    border: Border.all(
                                      color: Colors.white.withValues(alpha: 0.28),
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(
                                        Icons.military_tech_rounded,
                                        size: 15,
                                        color: Color(0xFFFDE68A),
                                      ),
                                      const SizedBox(width: 5),
                                      Flexible(
                                        child: Text(
                                          '${rank.title} · Cấp ${rank.level}',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontFamily: HFTypography.fontFamily,
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w700,
                                            color: Colors.white,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              },
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 6),
                      // Cụm nút kính mờ + nhân vật thể thao 3D
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              _HeroCircleBtn(
                                tooltip: 'Thư viện động tác',
                                icon: Icons.search_rounded,
                                onTap: () {
                                  AudioService().playTap();
                                  HapticFeedback.selectionClick();
                                  showExerciseEncyclopediaSheet(context, workout);
                                },
                              ),
                              const SizedBox(width: 6),
                              ListenableBuilder(
                                listenable: WorkoutReminderService.instance,
                                builder: (context, _) {
                                  final active = WorkoutReminderService
                                      .instance.config.enabled;
                                  return _HeroCircleBtn(
                                    tooltip: 'Nhắc nhở tập luyện hằng ngày',
                                    icon: active
                                        ? Icons.notifications_active_rounded
                                        : Icons.notifications_none_rounded,
                                    showDot: active,
                                    onTap: () {
                                      AudioService().playTap();
                                      HapticFeedback.selectionClick();
                                      showWorkoutReminderSheet(context);
                                    },
                                  );
                                },
                              ),
                              const SizedBox(width: 6),
                              Builder(
                                builder: (btnCtx) => _HeroCircleBtn(
                                  buttonKey:
                                      const ValueKey('open_workout_drawer_btn'),
                                  tooltip: 'Trung tâm công cụ & Cẩm nang',
                                  icon: Icons.menu_rounded,
                                  onTap: () {
                                    AudioService().playTap();
                                    HapticFeedback.selectionClick();
                                    Scaffold.of(btnCtx).openEndDrawer();
                                  },
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Padding(
                            padding: const EdgeInsets.only(right: 4),
                            child: Container(
                              width: 54,
                              height: 54,
                              padding: const EdgeInsets.all(2.5),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: Colors.white.withValues(alpha: 0.16),
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.45),
                                  width: 1.4,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: HFColors.emeraldBright
                                        .withValues(alpha: 0.28),
                                    blurRadius: 12,
                                    offset: const Offset(0, 4),
                                  ),
                                ],
                              ),
                              child: ClipOval(
                                child: user != null
                                    ? CircleAvatar(
                                        radius: 24,
                                        backgroundColor: Colors.white
                                            .withValues(alpha: 0.20),
                                        backgroundImage: resolveUserAvatarImage(
                                          user!,
                                          resizeWidth: 160,
                                        ),
                                      )
                                    : Container(
                                        color: Colors.white
                                            .withValues(alpha: 0.18),
                                        alignment: Alignment.center,
                                        child: const Icon(
                                          Icons.fitness_center_rounded,
                                          size: 24,
                                          color: Colors.white,
                                        ),
                                      ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  // TabBar kính mờ
                  Container(
                    height: 42,
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.20),
                      ),
                    ),
                    child: TabBar(
                      dividerColor: Colors.transparent,
                      indicatorSize: TabBarIndicatorSize.tab,
                      labelColor: HFColors.deepEmerald,
                      unselectedLabelColor: Colors.white.withValues(alpha: 0.90),
                      indicator: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.12),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      labelStyle: const TextStyle(
                        fontFamily: HFTypography.fontFamily,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                      ),
                      unselectedLabelStyle: const TextStyle(
                        fontFamily: HFTypography.fontFamily,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                      ),
                      tabs: const [
                        Tab(text: 'Tổng quan'),
                        Tab(text: 'Báo cáo'),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HeroCircleBtn extends StatelessWidget {
  const _HeroCircleBtn({
    this.buttonKey,
    required this.tooltip,
    required this.icon,
    required this.onTap,
    this.showDot = false,
  });

  final Key? buttonKey;
  final String tooltip;
  final IconData icon;
  final VoidCallback onTap;
  final bool showDot;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.white.withValues(alpha: 0.18),
        shape: const CircleBorder(),
        child: InkWell(
          key: buttonKey,
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.28),
              ),
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                Icon(icon, size: 18, color: Colors.white),
                if (showDot)
                  Positioned(
                    right: 6,
                    top: 6,
                    child: Container(
                      width: 7,
                      height: 7,
                      decoration: const BoxDecoration(
                        color: HFColors.calorie,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
