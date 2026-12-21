import 'package:flutter/material.dart';

import '../data/health_repository.dart';
import '../data/step_tracker.dart';
import '../models/user.dart';
import '../screens/health_coach_screen.dart';
import '../theme/app_theme.dart';
import '../utils/health_correlations.dart';
import '../utils/recorded_data.dart';
import '../utils/personal_baseline.dart';
import 'correlation_view.dart';

BoxDecoration _cardDecoration(BuildContext context) => BoxDecoration(
  color: AppTheme.surfaceOf(context),
  borderRadius: BorderRadius.circular(18),
);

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
            decoration: _cardDecoration(context).copyWith(
              border: Border.all(color: AppTheme.orange.withValues(alpha: 0.6)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.insights_rounded,
                      color: AppTheme.orange,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Lệch khỏi thường lệ của bạn',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                          color: AppTheme.textPrimaryOf(context),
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
        final metrics = RecordedData(user?.id ?? '', DateTime.now()).metrics(health.metrics);
        final insights = HealthCorrelations.find(metrics);

        return _InsightsCard(insights: insights, user: user);
      },
    );
  }
}

class _InsightsCard extends StatelessWidget {
  const _InsightsCard({required this.insights, required this.user});

  final List<CorrelationInsight> insights;
  final User? user;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.auto_awesome_rounded,
                color: AppTheme.primary,
                size: 20,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Phát hiện từ dữ liệu của bạn',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                    color: AppTheme.textPrimaryOf(context),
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
          if (user != null) ...[
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: () => showCorrelations(context, user!.id),
                style: FilledButton.styleFrom(
                  backgroundColor: AppTheme.primaryDark,
                  foregroundColor: Colors.white,
                  minimumSize: const Size(0, 48),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
                icon: const Icon(Icons.insights_rounded, size: 21),
                label: const Text('Xem biểu đồ tương quan', textAlign: TextAlign.center,
                    style: TextStyle(fontWeight: FontWeight.w600)),
              ),
            ),
          ],
        ],
      ),
    );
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
