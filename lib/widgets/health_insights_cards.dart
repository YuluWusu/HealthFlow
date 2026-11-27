import 'package:flutter/material.dart';

import '../data/health_repository.dart';
import '../data/step_tracker.dart';
import '../models/health_metric.dart';
import '../models/user.dart';
import '../screens/health_coach_screen.dart';
import '../theme/app_theme.dart';
import '../utils/health_achievements.dart';
import '../utils/health_correlations.dart';
import '../utils/health_demo_data.dart';
import '../utils/personal_baseline.dart';

BoxDecoration _cardDecoration() =>
    BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18));

/// Cảnh báo "lệch khỏi mức quen thuộc của chính bạn". Ẩn khi không có gì lệch.
class PersonalAlertsCard extends StatelessWidget {
  const PersonalAlertsCard({super.key, required this.health});

  final HealthRepository health;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: health,
      builder: (context, _) {
        final alerts = PersonalBaseline.detect(health.metrics);
        if (alerts.isEmpty) return const SizedBox.shrink();
        final shown = alerts.take(2).toList();

        return Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: _cardDecoration().copyWith(
              border: Border.all(color: AppTheme.orange.withValues(alpha: 0.6)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(
                      Icons.insights_rounded,
                      color: AppTheme.orange,
                      size: 20,
                    ),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Lệch khỏi thường lệ của bạn',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                for (final alert in shown) _AlertRow(alert: alert),
                const SizedBox(height: 6),
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'So với chính lịch sử của bạn, không phải ngưỡng chung. '
                        'Chỉ để tham khảo.',
                        style: TextStyle(
                          fontSize: 11,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const HealthCoachScreen(
                            initialQuestion:
                                'Có gì bất thường trong chỉ số của tôi?',
                          ),
                        ),
                      ),
                      child: const Text('Hỏi trợ lý'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _AlertRow extends StatelessWidget {
  const _AlertRow({required this.alert});

  final PersonalAlert alert;

  @override
  Widget build(BuildContext context) {
    final watch = alert.severity == PersonalAlertSeverity.watch;
    final color = watch ? AppTheme.orange : AppTheme.blue;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.15),
              shape: BoxShape.circle,
            ),
            child: Icon(
              alert.isIncrease
                  ? Icons.trending_up_rounded
                  : Icons.trending_down_rounded,
              color: color,
              size: 18,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  alert.title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 13.5,
                    color: AppTheme.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  alert.message,
                  style: const TextStyle(
                    fontSize: 12.5,
                    height: 1.4,
                    color: AppTheme.textSecondary,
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

/// Thử thách tuần, cấp độ, huy hiệu và các mối liên hệ tìm được trong dữ liệu.
class HealthProgressSection extends StatelessWidget {
  const HealthProgressSection({
    super.key,
    required this.health,
    required this.tracker,
    required this.user,
  });

  final HealthRepository health;
  final StepTracker tracker;
  final User? user;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([health, tracker]),
      builder: (context, _) {
        final progress = HealthAchievements.compute(
          health.metrics,
          todaySteps: tracker.todaySteps,
          stepGoal: tracker.goal,
        );
        final insights = HealthCorrelations.find(health.metrics);

        return Column(
          children: [
            _ChallengesCard(progress: progress),
            const SizedBox(height: 16),
            _InsightsCard(insights: insights, health: health, user: user),
          ],
        );
      },
    );
  }
}

class _ChallengesCard extends StatelessWidget {
  const _ChallengesCard({required this.progress});

  final HealthProgress progress;

  @override
  Widget build(BuildContext context) {
    final inLevel = HealthAchievements.pointsPerLevel - progress.pointsToNext;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Thử thách tuần này',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                    color: AppTheme.textPrimary,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: AppTheme.lightGreen,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  'Còn ${progress.daysLeftInWeek} ngày',
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.primary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Flexible(
                child: Text(
                  'Cấp ${progress.level} · ${progress.levelTitle}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  '${progress.points} điểm · 🔥 ${progress.streakDays} ngày',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.end,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppTheme.textSecondary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: inLevel / HealthAchievements.pointsPerLevel,
              minHeight: 6,
              color: AppTheme.primary,
              backgroundColor: AppTheme.lightGreen,
            ),
          ),
          const SizedBox(height: 14),
          for (final c in progress.challenges) _ChallengeRow(challenge: c),
          const SizedBox(height: 6),
          InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => _showBadges(context, progress),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        'Huy hiệu ${progress.unlockedBadges}/${progress.badges.length}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                        ),
                      ),
                      const Spacer(),
                      const Text(
                        'Xem tất cả',
                        style: TextStyle(fontSize: 12, color: AppTheme.primary),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 40,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: progress.badges.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 8),
                      itemBuilder: (context, i) =>
                          _BadgeDot(badge: progress.badges[i], size: 40),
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

  static void _showBadges(BuildContext context, HealthProgress progress) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.7,
        maxChildSize: 0.92,
        builder: (context, controller) => ListView(
          controller: controller,
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.black12,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'Huy hiệu (${progress.unlockedBadges}/${progress.badges.length})',
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 14),
            for (final b in progress.badges)
              Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: Row(
                  children: [
                    _BadgeDot(badge: b, size: 48),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            b.title,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          Text(
                            b.description,
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppTheme.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 6),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(4),
                            child: LinearProgressIndicator(
                              value: b.progress,
                              minHeight: 5,
                              color: AppTheme.primary,
                              backgroundColor: AppTheme.lightGreen,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      b.unlocked ? '✓' : b.progressText,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: b.unlocked
                            ? AppTheme.primary
                            : AppTheme.textSecondary,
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

class _BadgeDot extends StatelessWidget {
  const _BadgeDot({required this.badge, required this.size});

  final HealthBadge badge;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: badge.unlocked
            ? AppTheme.lightGreen
            : Colors.black.withValues(alpha: 0.05),
        border: badge.unlocked
            ? Border.all(color: AppTheme.primary, width: 2)
            : null,
      ),
      child: Opacity(
        opacity: badge.unlocked ? 1 : 0.3,
        child: Text(badge.emoji, style: TextStyle(fontSize: size * 0.5)),
      ),
    );
  }
}

class _ChallengeRow extends StatelessWidget {
  const _ChallengeRow({required this.challenge});

  final HealthChallenge challenge;

  @override
  Widget build(BuildContext context) {
    final c = challenge;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          Text(c.emoji, style: const TextStyle(fontSize: 20)),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  c.title,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: c.progress,
                    minHeight: 6,
                    color: c.done ? AppTheme.primary : AppTheme.blue,
                    backgroundColor: Colors.black.withValues(alpha: 0.06),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          c.done
              ? const Icon(
                  Icons.check_circle_rounded,
                  color: AppTheme.primary,
                  size: 22,
                )
              : Text(
                  '${c.current}/${c.target} ${c.unit}',
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppTheme.textSecondary,
                  ),
                ),
        ],
      ),
    );
  }
}

class _InsightsCard extends StatelessWidget {
  const _InsightsCard({
    required this.insights,
    required this.health,
    required this.user,
  });

  final List<CorrelationInsight> insights;
  final HealthRepository health;
  final User? user;

  bool get _fewData =>
      health.metrics
          .where((m) => !m.type.isDerived && m.type != HealthMetricType.steps)
          .length <
      20;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(
                Icons.auto_awesome_rounded,
                color: AppTheme.primary,
                size: 20,
              ),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Phát hiện từ dữ liệu của bạn',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                    color: AppTheme.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (insights.isEmpty)
            const Text(
              'Ghi chỉ số ít nhất 7 ngày để app tìm mối liên hệ giữa giấc ngủ, '
              'vận động, nhịp tim và huyết áp của riêng bạn.',
              style: TextStyle(
                fontSize: 12.5,
                height: 1.45,
                color: AppTheme.textSecondary,
              ),
            )
          else ...[
            for (final c in insights) _InsightRow(insight: c),
            const Text(
              'Đây là mối liên hệ thống kê trong dữ liệu của bạn, chưa chắc là nguyên nhân.',
              style: TextStyle(fontSize: 11, color: AppTheme.textSecondary),
            ),
          ],
          if (user != null && (health.hasDemoData || _fewData)) ...[
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => health.hasDemoData
                    ? _removeDemo(context)
                    : _createDemo(context),
                icon: Icon(
                  health.hasDemoData
                      ? Icons.delete_outline_rounded
                      : Icons.science_outlined,
                  size: 18,
                ),
                label: Text(
                  health.hasDemoData
                      ? 'Xóa dữ liệu mẫu'
                      : 'Chưa đủ dữ liệu? Tạo dữ liệu mẫu để xem thử',
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _createDemo(BuildContext context) async {
    final u = user;
    if (u == null) return;
    final messenger = ScaffoldMessenger.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Tạo dữ liệu mẫu?'),
        content: const Text(
          'App sẽ thêm khoảng 5 tuần số liệu giả (giấc ngủ, nhịp tim, huyết áp, bước '
          'chân...) có ghi chú "[Demo]" để bạn xem thử các tính năng phân tích.\n\n'
          'Dữ liệu này được lưu như dữ liệu thật và có thể đồng bộ lên đám mây cho '
          'tới khi bạn bấm "Xóa dữ liệu mẫu".',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Hủy'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Tạo'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await health.addAll(HealthDemoData.generate(u.id));
    messenger.showSnackBar(
      const SnackBar(content: Text('Đã thêm dữ liệu mẫu.')),
    );
  }

  Future<void> _removeDemo(BuildContext context) async {
    final u = user;
    if (u == null) return;
    final messenger = ScaffoldMessenger.of(context);
    final n = await health.removeDemo(u.id);
    messenger.showSnackBar(SnackBar(content: Text('Đã xóa $n bản ghi mẫu.')));
  }
}

class _InsightRow extends StatelessWidget {
  const _InsightRow({required this.insight});

  final CorrelationInsight insight;

  @override
  Widget build(BuildContext context) {
    final strong = insight.strength == CorrelationStrength.strong;
    final r = insight.r.toStringAsFixed(2).replaceAll('.', ',');
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(insight.emoji, style: const TextStyle(fontSize: 22)),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        insight.title,
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 13.5,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: (strong ? AppTheme.primary : AppTheme.blue)
                            .withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        strong ? 'Rõ' : 'Vừa',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: strong ? AppTheme.primary : AppTheme.blue,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  insight.message,
                  style: const TextStyle(
                    fontSize: 12.5,
                    height: 1.4,
                    color: AppTheme.textSecondary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'r = $r · ${insight.n} ngày',
                  style: const TextStyle(
                    fontSize: 10.5,
                    color: AppTheme.textSecondary,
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
