import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/auth_scope.dart';
import '../data/calisthenics_catalog.dart';
import '../data/workout_repository.dart';
import '../design_system/design_system.dart';
import '../models/calisthenics_models.dart';
import '../services/audio_service.dart';
import '../theme/app_theme.dart';
import 'active_workout_screen.dart';
import 'calisthenics_timer_screen.dart';

/// Mở màn hình Cẩm nang Calisthenics & Hướng dẫn tập theo phương pháp Đòn bẩy.
void openCalisthenicsGuidesScreen(
  BuildContext context,
  WorkoutRepository workout,
) {
  AudioService().playTap();
  HapticFeedback.selectionClick();
  Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => CalisthenicsGuidesScreen(workout: workout),
    ),
  );
}

class _GuideTopic {
  const _GuideTopic({
    required this.id,
    required this.icon,
    required this.color,
    required this.title,
    required this.summary,
    required this.bullets,
    required this.tableRows,
    this.actionLabel,
  });

  final String id;
  final IconData icon;
  final Color color;
  final String title;
  final String summary;
  final List<String> bullets;
  final List<(String, String)> tableRows;
  final String? actionLabel;
}

const List<_GuideTopic> _kTopics = [
  _GuideTopic(
    id: 'leverage_physics',
    icon: Icons.architecture_rounded,
    color: HFColors.primary,
    title: '1. Nguyên lý Đòn bẩy & Mở góc',
    summary: 'Tăng tải bằng cách vươn dài cánh tay đòn thay vì nhảy cóc.',
    bullets: [
      'Khi duỗi chân từ Tuck → Straddle → Full, khối tâm lùi xa khớp vai làm mô-men lực tăng theo cấp số nhân.',
      'Người cao hơn có cánh tay đòn dài hơn ở các bài giữ ngang (Planche, Front Lever, Dragon Flag).',
      'Chỉ chuyển lên bậc mới khi giữ/lặp sạch bậc hiện tại không sụp bả vai hay gãy hông.',
    ],
    tableRows: [
      ('Tuck (Co gối)', '~40–45% mô-men Full'),
      ('Adv. Tuck (Mở hông)', '~55–60% mô-men Full'),
      ('Straddle (Tách chân)', '~80–84% mô-men Full'),
      ('Full (Duỗi thẳng)', '100% mô-men chuẩn'),
    ],
  ),
  _GuideTopic(
    id: 'session_structure',
    icon: Icons.schedule_rounded,
    color: HFColors.hydrationDeep,
    title: '2. Cấu trúc Buổi tập & Nghỉ 3 phút',
    summary: 'Nghỉ đủ lâu giữa các hiệp nặng để không tụt lực thần kinh.',
    bullets: [
      '5 phút đầu: làm nóng cổ tay, bả vai và khớp hông theo đúng nhóm bài sắp tập.',
      '1–2 hiệp dò ngưỡng (Baseline): tập bậc nhẹ hơn 1 nấc để vào khớp và kiểm tra thể trạng.',
      '3–5 hiệp chính: nghỉ đủ 2.5 – 3 phút giữa các hiệp Skill nặng; dừng trước ngưỡng kiệt sức 1–2 giây/lần lặp.',
    ],
    tableRows: [
      ('Skill tĩnh & Sức mạnh', '3–5 hiệp · Nghỉ 150–180s'),
      ('Tăng cơ & Bổ trợ', '3–4 hiệp · Nghỉ 60–90s'),
      ('Sức bền / EMOM', '8–12 phút · Nghỉ theo nhịp'),
    ],
  ),
  _GuideTopic(
    id: 'isometric_table',
    icon: Icons.timer_outlined,
    color: Color(0xFF7C3AED),
    title: '3. Cách chia hiệp Giữ tĩnh (Isometrics)',
    summary: 'Không giữ gồng tới sập form ở mọi hiệp; gom đủ tổng giây sạch.',
    bullets: [
      'Sức mạnh giữ tĩnh gắn chặt với góc khớp bạn đang giữ (khóa thẳng khuỷu, đẩy đầy hoặc ghìm bả vai).',
      'Mỗi hiệp chỉ nên giữ khoảng 60–70% mức giữ tối đa (Max Hold) để tích lũy 25–40 giây chất lượng.',
    ],
    tableRows: [
      ('Max giữ 6–8 giây', '5–6 hiệp × 4 giây sạch'),
      ('Max giữ 10–14 giây', '4–5 hiệp × 7–8 giây'),
      ('Max giữ 15–22 giây', '4 hiệp × 11–14 giây'),
      ('Max giữ ≥ 25 giây', 'Đủ chuẩn lên bậc kế tiếp'),
    ],
    actionLabel: 'Mở bấm giờ Giữ tĩnh',
  ),
  _GuideTopic(
    id: 'autoregulation',
    icon: Icons.tune_rounded,
    color: HFColors.calorie,
    title: '4. Tự điều chỉnh theo thể trạng ngày',
    summary: 'Tiến bộ chỉ xuất hiện sau khi cơ thể hồi phục khỏi mỏi thần kinh.',
    bullets: [
      'Kiểm tra ở hiệp chính đầu tiên: nếu giữ/kéo bằng hoặc vượt buổi trước → tiếp tục giáo án chính.',
      'Nếu thời gian giữ tụt hơn 20% do thiếu ngủ hoặc mỏi gân → lùi 1 bậc dễ hơn (Regression) để giữ kỹ thuật.',
      'Xen kẽ ngày Đẩy – ngày Kéo – ngày Chân/Lõi hoặc nghỉ cách ngày cho cùng một nhóm gân tay thẳng.',
    ],
    tableRows: [
      ('Hiệp đầu ≥ 95% kỷ lục', 'Tập đủ 4–5 hiệp mục tiêu'),
      ('Hiệp đầu 80–90%', 'Giảm còn 3 hiệp gọn'),
      ('Hiệp đầu < 80% / nhói khớp', 'Lùi 1 bậc hoặc tập linh hoạt'),
    ],
  ),
  _GuideTopic(
    id: 'dynamic_safety',
    icon: Icons.autorenew_rounded,
    color: HFColors.tealDeep,
    title: '5. An toàn Gân khớp & Freestyle 360',
    summary: 'Mô gân thích nghi chậm hơn cơ bắp; thả xà đúng đỉnh không trọng lực.',
    bullets: [
      'Gân cổ tay, gân nhị đầu (Back Lever / RTO / Planche) cần nhiều tuần tải ổn định trước khi tăng bậc.',
      'Luôn khóa ngón cái vòng dưới thanh xà (Hook Grip) khi tập Tap Swing, Baby Giant và 360.',
      'Mọi pha đổi tay, Ollie hay xoay 180/360 chỉ thực hiện tại đỉnh văng (điểm Zero-G khi cơ thể hết bay lên và chưa rơi xuống).',
    ],
    tableRows: [
      ('Swing 180 / 360', 'Thả tay ở cuối pha văng trước'),
      ('Ollie / Bar Hop', 'Khuỷu hơi mở đàn hồi khi đáp'),
      ('Giant / Geinger', 'Bắt buộc có nệm dày / dây Straps'),
    ],
    actionLabel: 'Tập bộ bổ trợ Swing & 360',
  ),
];

class CalisthenicsGuidesScreen extends StatefulWidget {
  const CalisthenicsGuidesScreen({super.key, required this.workout});

  final WorkoutRepository workout;

  @override
  State<CalisthenicsGuidesScreen> createState() =>
      _CalisthenicsGuidesScreenState();
}

class _CalisthenicsGuidesScreenState extends State<CalisthenicsGuidesScreen> {
  String _expandedId = _kTopics.first.id;

  void _handleAction(BuildContext context, _GuideTopic topic) {
    AudioService().playTap();
    if (topic.id == 'isometric_table') {
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => CalisthenicsTimerScreen(
            repository: widget.workout,
            initialMode: CalisthenicsMode.staticHold,
          ),
        ),
      );
      return;
    }
    if (topic.id == 'dynamic_safety') {
      final preset =
          CalisthenicsCatalog.findPresetById('supp-dynamic-swing-360');
      if (preset == null) return;
      final user = AuthScope.maybeOf(context, listen: false)?.currentUser;
      final w = preset.toWorkout(weightKg: user?.weightKg);
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => ActiveWorkoutScreen(
            repository: widget.workout,
            workout: w,
            exercises: preset.toExerciseMaps(),
            initialRestSeconds: preset.restSeconds,
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final bg = AppTheme.backgroundOf(context);
    final surface = AppTheme.surfaceOf(context);
    final textPrimary = AppTheme.textPrimaryOf(context);
    final textSecondary = AppTheme.textSecondaryOf(context);
    final border = HFColors.borderOf(context);

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: bg,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        iconTheme: IconThemeData(color: textPrimary),
        title: Text(
          'Cẩm nang Calisthenics',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: textPrimary,
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 28),
        children: [
          for (final t in _kTopics)
            Builder(
              builder: (context) {
                final open = _expandedId == t.id;
                return Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  decoration: BoxDecoration(
                    color: surface,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: open
                          ? t.color.withValues(alpha: 0.45)
                          : border,
                      width: open ? 1.4 : 1.0,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      InkWell(
                        key: ValueKey('guide_topic_${t.id}'),
                        borderRadius: BorderRadius.circular(20),
                        onTap: () {
                          HapticFeedback.selectionClick();
                          setState(() {
                            _expandedId = open ? '' : t.id;
                          });
                        },
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Row(
                            children: [
                              Container(
                                width: 40,
                                height: 40,
                                decoration: BoxDecoration(
                                  color: t.color.withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Icon(t.icon, color: t.color, size: 21),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      t.title,
                                      style: TextStyle(
                                        fontSize: 14.5,
                                        fontWeight: FontWeight.w800,
                                        color: textPrimary,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      t.summary,
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Icon(
                                open
                                    ? Icons.keyboard_arrow_up_rounded
                                    : Icons.keyboard_arrow_down_rounded,
                                color: textSecondary,
                              ),
                            ],
                          ),
                        ),
                      ),
                      if (open) ...[
                        Divider(height: 1, color: border),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              for (final b in t.bullets)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 7),
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Padding(
                                        padding: const EdgeInsets.only(top: 6),
                                        child: Container(
                                          width: 5,
                                          height: 5,
                                          decoration: BoxDecoration(
                                            color: t.color,
                                            shape: BoxShape.circle,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          b,
                                          style: TextStyle(
                                            fontSize: 12.8,
                                            height: 1.4,
                                            color: textPrimary,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              const SizedBox(height: 6),
                              Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: bg,
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: Column(
                                  children: [
                                    for (var i = 0;
                                        i < t.tableRows.length;
                                        i++) ...[
                                      Padding(
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 4,
                                        ),
                                        child: Row(
                                          children: [
                                            Expanded(
                                              child: Text(
                                                t.tableRows[i].$1,
                                                style: TextStyle(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w700,
                                                  color: textPrimary,
                                                ),
                                              ),
                                            ),
                                            Text(
                                              t.tableRows[i].$2,
                                              style: TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w700,
                                                color: t.color,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      if (i < t.tableRows.length - 1)
                                        Divider(height: 6, color: border),
                                    ],
                                  ],
                                ),
                              ),
                              if (t.actionLabel != null) ...[
                                const SizedBox(height: 10),
                                SizedBox(
                                  width: double.infinity,
                                  child: ElevatedButton.icon(
                                    onPressed: () => _handleAction(context, t),
                                    icon: const Icon(
                                      Icons.play_arrow_rounded,
                                      size: 18,
                                    ),
                                    label: Text(
                                      t.actionLabel!,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: t.color,
                                      foregroundColor: Colors.white,
                                      elevation: 0,
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 11,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(14),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                );
              },
            ),
        ],
      ),
    );
  }
}
