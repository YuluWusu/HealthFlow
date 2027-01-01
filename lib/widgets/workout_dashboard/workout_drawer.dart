import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../data/workout_repository.dart';
import '../../design_system/design_system.dart';
import '../../features/pose_vision/screens/live_pose_screen.dart';
import '../../models/calisthenics_models.dart';
import '../../screens/calisthenics_guides_screen.dart';
import '../../screens/calisthenics_level_test_sheet.dart';
import '../../screens/calisthenics_skill_screen.dart';
import '../../screens/calisthenics_timer_screen.dart';
import '../../screens/calisthenics_toolkit_sheet.dart';
import '../../screens/custom_workout_screens.dart';
import '../../screens/leverage_roadmap_screen.dart';
import '../../screens/workout_history_sheet.dart';
import '../../screens/workout_screen.dart';
import '../../services/audio_service.dart';
import '../../services/workout_reminder_service.dart';
import '../../theme/app_theme.dart';

/// Drawer bên phải (`endDrawer`) cho Module Bài tập — gom gọn toàn bộ công cụ,
/// sơ đồ cây 2D, cẩm nang, máy tính đòn bẩy/1RM và quản lý lịch tập để màn hình
/// chính thoáng đãng, không nhồi nhét.
class WorkoutDrawer extends StatelessWidget {
  const WorkoutDrawer({super.key, required this.workout});

  final WorkoutRepository workout;

  @override
  Widget build(BuildContext context) {
    final bg = AppTheme.backgroundOf(context);
    final surface = AppTheme.surfaceOf(context);
    final textPrimary = AppTheme.textPrimaryOf(context);
    final textSecondary = AppTheme.textSecondaryOf(context);
    final border = HFColors.borderOf(context);

    void closeAndRun(void Function(BuildContext navCtx) action) {
      AudioService().playTap();
      HapticFeedback.selectionClick();
      final nav = Navigator.of(context);
      nav.pop();
      action(nav.context);
    }

    Widget section(String title, List<Widget> items) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(left: 6, bottom: 6),
              child: Text(
                title,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.7,
                  color: textSecondary,
                ),
              ),
            ),
            Material(
              color: surface,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
                side: BorderSide(color: border),
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  for (var i = 0; i < items.length; i++) ...[
                    items[i],
                    if (i < items.length - 1)
                      Divider(
                        height: 1,
                        indent: 56,
                        endIndent: 14,
                        color: border,
                      ),
                  ],
                ],
              ),
            ),
          ],
        ),
      );
    }

    Widget item({
      Key? key,
      required IconData icon,
      required Color color,
      required String label,
      String? subtitle,
      required VoidCallback onTap,
    }) {
      return ListTile(
        key: key,
        dense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
        leading: Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(11),
          ),
          child: Icon(icon, size: 19, color: color),
        ),
        title: Text(
          label,
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
            color: textPrimary,
          ),
        ),
        subtitle: subtitle == null
            ? null
            : Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 11.5, color: textSecondary),
              ),
        trailing: Icon(
          Icons.chevron_right_rounded,
          size: 19,
          color: textSecondary,
        ),
        onTap: onTap,
      );
    }

    return Drawer(
      key: const ValueKey('workout_end_drawer'),
      backgroundColor: bg,
      child: ListenableBuilder(
        listenable: workout,
        builder: (context, _) {
          final records = workout.calisthenicsRecords;
          final overall = records.overallLeverageGrade;
          final rank = workout.streetRank;

          return Column(
            children: [
              Container(
                width: double.infinity,
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      HFColors.deepEmerald,
                      HFColors.primary,
                      HFColors.teal,
                    ],
                  ),
                ),
                child: SafeArea(
                  bottom: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
                    child: Row(
                      children: [
                        Container(
                          width: 48,
                          height: 48,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(15),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.35),
                            ),
                          ),
                          child: Text(
                            overall.label,
                            style: const TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.w900,
                              color: Colors.white,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Trung tâm Bài tập',
                                style: TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${rank.title} · Hạng ${overall.label} (${workout.minutesToday}/${workout.effectiveDailyMinuteGoal}p)',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Colors.white.withValues(alpha: 0.88),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.only(bottom: 24),
                  children: [
                    section('CÂY KỸ NĂNG & CẨM NANG', [
                      item(
                        key: const ValueKey('drawer_skill_tree_btn'),
                        icon: Icons.account_tree_rounded,
                        color: HFColors.primary,
                        label: 'Sơ đồ cây kỹ năng',
                        subtitle: '5 nhánh & Skill Động 360',
                        onTap: () => closeAndRun(
                          (ctx) => openLeverageRoadmapScreen(ctx, workout),
                        ),
                      ),
                      item(
                        key: const ValueKey('drawer_2d_graph_btn'),
                        icon: Icons.hub_rounded,
                        color: HFColors.tealDeep,
                        label: 'Bản đồ mạng lưới 2D',
                        subtitle: 'Toàn cảnh liên kết chéo như Web',
                        onTap: () => closeAndRun(
                          (ctx) => openLeverageRoadmapScreen(
                            ctx,
                            workout,
                            initialFull2d: true,
                          ),
                        ),
                      ),
                      item(
                        key: const ValueKey('drawer_level_picker_btn'),
                        icon: Icons.tune_rounded,
                        color: const Color(0xFFF59E0B),
                        label: 'Chọn mốc kỹ năng',
                        subtitle:
                            'Đẩy ${records.effectiveGradeFor(LeveragePillar.push).label} · Kéo ${records.effectiveGradeFor(LeveragePillar.pull).label} · Lõi ${records.effectiveGradeFor(LeveragePillar.core).label} · Chân ${records.effectiveGradeFor(LeveragePillar.legs).label}',
                        onTap: () => closeAndRun(
                          (ctx) => showCalisthenicsLevelTestSheet(ctx, workout),
                        ),
                      ),
                      item(
                        key: const ValueKey('drawer_guides_btn'),
                        icon: Icons.menu_book_rounded,
                        color: const Color(0xFF6366F1),
                        label: 'Cẩm nang Calisthenics',
                        subtitle: 'Đòn bẩy, nghỉ 3 phút, giữ tĩnh & Zero-G',
                        onTap: () => closeAndRun(
                          (ctx) => openCalisthenicsGuidesScreen(ctx, workout),
                        ),
                      ),
                    ]),
                    section('CÔNG CỤ THỰC CHIẾN', [
                      item(
                        key: const ValueKey('drawer_toolkit_btn'),
                        icon: Icons.calculate_rounded,
                        color: HFColors.primary,
                        label: 'Đòn bẩy cơ thể & Tính 1RM',
                        subtitle: 'Mô phỏng tỷ lệ người & quy đổi tạ đeo',
                        onTap: () => closeAndRun(
                          (ctx) => showCalisthenicsToolkitSheet(ctx),
                        ),
                      ),
                      item(
                        icon: Icons.videocam_rounded,
                        color: HFColors.hydrationDeep,
                        label: 'Camera đếm nhịp & Sửa form',
                        subtitle: 'Hít đất, Squat, Kéo xà, Plank, Front Lever',
                        onTap: () => closeAndRun(
                          (ctx) => Navigator.of(ctx).push(
                            MaterialPageRoute<void>(
                              builder: (_) => const LivePoseScreen(),
                            ),
                          ),
                        ),
                      ),
                      item(
                        icon: Icons.av_timer_rounded,
                        color: HFColors.calorie,
                        label: 'Bấm giờ tập (5 chế độ)',
                        subtitle: 'EMOM, Tabata, AMRAP, Giữ tĩnh, Tháp Reps',
                        onTap: () => closeAndRun(
                          (ctx) => Navigator.of(ctx).push(
                            MaterialPageRoute<void>(
                              builder: (_) => CalisthenicsTimerScreen(
                                repository: workout,
                                initialMode: CalisthenicsMode.emom,
                              ),
                            ),
                          ),
                        ),
                      ),
                      item(
                        icon: Icons.emoji_events_rounded,
                        color: const Color(0xFFEAB308),
                        label: 'Kỷ lục cá nhân (PR)',
                        subtitle: 'Max Reps & Max Hold giây',
                        onTap: () => closeAndRun(
                          (ctx) => showCalisthenicsPrBoardSheet(ctx, workout),
                        ),
                      ),
                    ]),
                    section('QUẢN LÝ TẬP LUYỆN', [
                      item(
                        icon: Icons.search_rounded,
                        color: HFColors.tealDeep,
                        label: 'Thư viện động tác',
                        subtitle: '${workout.exerciseCatalog.length} động tác chuẩn',
                        onTap: () => closeAndRun(
                          (ctx) => showExerciseEncyclopediaSheet(ctx, workout),
                        ),
                      ),
                      item(
                        icon: Icons.playlist_add_check_rounded,
                        color: HFColors.primary,
                        label: 'Chương trình tự tạo',
                        subtitle: workout.customPlans.isEmpty
                            ? 'Ghép bài & tạ riêng'
                            : 'Đã lưu ${workout.customPlans.length} lộ trình',
                        onTap: () => closeAndRun(
                          (ctx) => openCustomWorkoutListScreen(ctx),
                        ),
                      ),
                      item(
                        icon: Icons.calendar_month_rounded,
                        color: const Color(0xFF8B5CF6),
                        label: 'Mục tiêu tuần & Nhắc lịch',
                        subtitle:
                            '${workout.goalSettings.weeklyDaysGoal} ngày/tuần · ${workout.effectiveDailyMinuteGoal} phút/ngày',
                        onTap: () => closeAndRun(
                          (ctx) => editWeeklyGoalSettings(ctx, workout),
                        ),
                      ),
                      item(
                        icon: Icons.notifications_active_outlined,
                        color: HFColors.calorie,
                        label: 'Giờ nhắc tập hằng ngày',
                        onTap: () => closeAndRun(
                          (ctx) => showWorkoutReminderSheet(ctx),
                        ),
                      ),
                      item(
                        icon: Icons.history_rounded,
                        color: textSecondary,
                        label: 'Nhật ký buổi tập',
                        onTap: () => closeAndRun(
                          (ctx) => openWorkoutHistoryScreen(ctx, workout),
                        ),
                      ),
                    ]),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
