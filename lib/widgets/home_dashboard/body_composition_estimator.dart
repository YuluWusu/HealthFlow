import 'package:flutter/material.dart';

import '../../data/health_repository.dart';
import '../../models/health_metric.dart';
import '../../models/user.dart';
import '../../theme/app_theme.dart';
import '../../utils/health_assessor.dart';

/// Tổng hợp chỉ số thành phần cơ thể thực tế từ hồ sơ & nhật ký cân nặng.
/// Tuyệt đối không bịa số liệu: nếu thiếu chiều cao hoặc cân nặng thì trả `null`.
@immutable
class BodyCompositionSnapshot {
  const BodyCompositionSnapshot({
    required this.weightKg,
    required this.weightDeltaKg,
    required this.bmi,
    required this.bmiStatus,
    required this.estimatedBodyFatPct,
    required this.estimatedMusclePct,
    required this.hasWeightRecord,
    required this.isMale,
  });

  final double? weightKg;
  final double? weightDeltaKg;
  final double? bmi;
  final HealthStatus bmiStatus;

  /// Ước tính % mỡ cơ thể theo công thức Deurenberg (chỉ khi đủ BMI, tuổi, giới tính).
  final double? estimatedBodyFatPct;

  /// Ước tính % cơ xương tương đối từ khối lượng nạc Boer.
  final double? estimatedMusclePct;

  final bool hasWeightRecord;
  final bool isMale;

  factory BodyCompositionSnapshot.fromData({
    required User? user,
    required HealthRepository health,
  }) {
    final latestWeightMetric = health.latestOf(HealthMetricType.weight);
    final trend = health.trendOf(HealthMetricType.weight);
    final double? weightKg = latestWeightMetric?.value ??
        ((user != null && user.weightKg > 0) ? user.weightKg : null);
    final double? heightCm =
        (user != null && user.heightCm > 0) ? user.heightCm : null;
    final bool isMale = (user?.gender.toLowerCase() ?? 'female') == 'male';
    final int age = (user?.age ?? 25).clamp(10, 100);

    final double? bmi = (weightKg != null && heightCm != null)
        ? HealthAssessor.calculateBmi(weightKg, heightCm)
        : null;
    final HealthStatus bmiStatus =
        bmi != null ? HealthAssessor.bmi(bmi) : HealthStatus.noData;

    double? bodyFatPct;
    double? musclePct;
    if (bmi != null && weightKg != null && heightCm != null) {
      // Deurenberg body fat % estimation (validated population formula)
      final rawBf = 1.20 * bmi + 0.23 * age - 10.8 * (isMale ? 1 : 0) - 5.4;
      bodyFatPct = ((rawBf.clamp(5.0, 52.0)) * 10).round() / 10;

      // Boer lean body mass (kg) -> relative skeletal muscle % estimate
      final rawLbm = isMale
          ? (0.407 * weightKg + 0.267 * heightCm - 19.2)
          : (0.252 * weightKg + 0.473 * heightCm - 48.3);
      final clampedLbm = rawLbm.clamp(weightKg * 0.42, weightKg * 0.90);
      final rawMuscle = (clampedLbm / weightKg) * 53.0;
      musclePct = ((rawMuscle.clamp(22.0, 52.0)) * 10).round() / 10;
    }

    final delta = (trend.hasPrevious && trend.difference.abs() >= 0.05)
        ? trend.difference
        : null;

    return BodyCompositionSnapshot(
      weightKg: weightKg,
      weightDeltaKg: delta,
      bmi: bmi,
      bmiStatus: bmiStatus,
      estimatedBodyFatPct: bodyFatPct,
      estimatedMusclePct: musclePct,
      hasWeightRecord: latestWeightMetric != null,
      isMale: isMale,
    );
  }
}

/// Bảng chi tiết giải thích các chỉ số cơ thể trên mô hình 3D.
Future<void> showBodyCompositionSheet(
  BuildContext context, {
  required BodyCompositionSnapshot snapshot,
  VoidCallback? onQuickWeight,
  VoidCallback? onOpenHealth,
}) {
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: AppTheme.surfaceOf(context),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (ctx) {
      final textPrimary = AppTheme.textPrimaryOf(ctx);
      final textSecondary = AppTheme.textSecondaryOf(ctx);
      final border = AppTheme.borderColorOf(ctx);

      Widget metricRow({
        required IconData icon,
        required Color color,
        required String label,
        required String value,
        required String note,
      }) {
        return Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppTheme.elevatedSurfaceOf(ctx),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: border),
          ),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.14),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: color, size: 19),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: textPrimary,
                      ),
                    ),
                    Text(
                      note,
                      style: TextStyle(fontSize: 11, color: textSecondary),
                    ),
                  ],
                ),
              ),
              Text(
                value,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: color,
                ),
              ),
            ],
          ),
        );
      }

      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: border,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                'Phân tích thể trạng cơ thể',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: textPrimary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Tổng hợp từ hồ sơ cá nhân & nhật ký cân nặng thực tế của bạn.',
                style: TextStyle(fontSize: 12.5, color: textSecondary),
              ),
              const SizedBox(height: 14),
              metricRow(
                icon: Icons.monitor_weight_rounded,
                color: const Color(0xFF10B981),
                label: 'Cân nặng',
                value: snapshot.weightKg != null
                    ? '${snapshot.weightKg!.toStringAsFixed(1)} kg'
                    : 'Chưa có',
                note: snapshot.hasWeightRecord
                    ? 'Từ lần ghi gần nhất'
                    : 'Chưa ghi nhật ký cân nặng',
              ),
              metricRow(
                icon: Icons.water_drop_rounded,
                color: const Color(0xFF14B8A6),
                label: 'Mỡ cơ thể',
                value: snapshot.estimatedBodyFatPct != null
                    ? '${snapshot.estimatedBodyFatPct!.toStringAsFixed(1)}%'
                    : 'Chưa có',
                note: 'Ước tính từ BMI, tuổi & giới tính (Deurenberg)',
              ),
              metricRow(
                icon: Icons.fitness_center_rounded,
                color: const Color(0xFF0EA5E9),
                label: 'Khối lượng cơ',
                value: snapshot.estimatedMusclePct != null
                    ? '${snapshot.estimatedMusclePct!.toStringAsFixed(1)}%'
                    : 'Chưa có',
                note: 'Ước tính từ chỉ số cơ thể (Boer)',
              ),
              metricRow(
                icon: Icons.accessibility_new_rounded,
                color: AppTheme.primary,
                label: 'BMI',
                value: snapshot.bmi != null
                    ? '${snapshot.bmi!.toStringAsFixed(1)} · ${snapshot.bmiStatus.label}'
                    : 'Chưa có',
                note: 'Ngưỡng chuẩn Châu Á (WHO)',
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  if (onQuickWeight != null)
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: () {
                          Navigator.of(ctx).pop();
                          onQuickWeight();
                        },
                        style: FilledButton.styleFrom(
                          backgroundColor: AppTheme.primary,
                          foregroundColor: Colors.white,
                          minimumSize: const Size.fromHeight(44),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        icon: const Icon(Icons.edit_rounded, size: 17),
                        label: const Text('Cập nhật cân'),
                      ),
                    ),
                  if (onQuickWeight != null && onOpenHealth != null)
                    const SizedBox(width: 10),
                  if (onOpenHealth != null)
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () {
                          Navigator.of(ctx).pop();
                          onOpenHealth();
                        },
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size.fromHeight(44),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: const Text('Xem Sức khỏe'),
                      ),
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
