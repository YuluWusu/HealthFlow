import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../data/app_scope.dart';
import '../../data/auth_scope.dart';
import '../../design_system/design_system.dart';
import '../../models/health_metric.dart';
import '../../services/audio_service.dart';
import '../../utils/health_assessor.dart';

/// Công cụ tính BMI tương tác & cập nhật trực tiếp **Chiều cao + Cân nặng**
/// (`User.heightCm` là nguồn dữ liệu gốc duy nhất cho chiều cao; sau khi lưu sẽ
/// tự động tính lại toàn bộ lịch sử BMI trong `health_metrics`).
Future<void> showBmiCalculatorSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (_) => const _BmiCalculatorSheet(),
  );
}

class _BmiCalculatorSheet extends StatefulWidget {
  const _BmiCalculatorSheet();

  @override
  State<_BmiCalculatorSheet> createState() => _BmiCalculatorSheetState();
}

class _BmiCalculatorSheetState extends State<_BmiCalculatorSheet> {
  late double _heightCm;
  late double _weightKg;
  bool _initialized = false;
  bool _saving = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    _initialized = true;
    final user = AuthScope.of(context, listen: false).currentUser;
    final latestWeight =
        AppScope.of(context).health.latestOf(HealthMetricType.weight)?.value;
    _heightCm = (user != null && user.heightCm >= 100 && user.heightCm <= 230)
        ? user.heightCm
        : 168.0;
    final w = latestWeight ?? user?.weightKg ?? 62.0;
    _weightKg = w.clamp(25.0, 200.0);
  }

  Color _statusColor(HealthLevel level) {
    switch (level) {
      case HealthLevel.normal:
        return HFColors.primary;
      case HealthLevel.caution:
        return HFColors.warning;
      case HealthLevel.alert:
        return HFColors.danger;
      case HealthLevel.unknown:
        return HFColors.textSecondary;
    }
  }

  Future<void> _save() async {
    if (_saving) return;
    final auth = AuthScope.of(context, listen: false);
    final health = AppScope.of(context).health;
    final user = auth.currentUser;
    if (user == null) return;

    setState(() => _saving = true);
    HapticFeedback.lightImpact();
    AudioService().playSuccess();

    try {
      await auth.updateProfile(
        heightCm: _heightCm,
        weightKg: _weightKg,
      );
      await health.addMetric(
        HealthMetric(
          id: 'metric-weight-${DateTime.now().microsecondsSinceEpoch}',
          userId: user.id,
          type: HealthMetricType.weight,
          value: double.parse(_weightKg.toStringAsFixed(1)),
          recordedAt: DateTime.now(),
          note: 'Cập nhật từ công cụ tính BMI',
          source: 'manual',
        ),
        heightCm: _heightCm,
      );
      await health.recalculateAllBmi(user.id, heightCm: _heightCm);
      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.floating,
            content: Text(
              'Đã cập nhật ${_heightCm.round()} cm · ${_weightKg.toStringAsFixed(1)} kg và đồng bộ lại chỉ số BMI.',
            ),
          ),
        );
    } catch (_) {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = AuthScope.of(context, listen: false).currentUser;
    final bmi = HealthAssessor.calculateBmi(_weightKg, _heightCm) ?? 0;
    final status = HealthAssessor.bmi(bmi);
    final color = _statusColor(status.level);
    final normalWeight =
        HealthAssessor.normalRange(HealthMetricType.weight, heightCm: _heightCm);

    final isMale = (user?.gender.toLowerCase() ?? 'female') == 'male';
    final age = (user?.age ?? 25).clamp(10, 100);
    final bodyFat = (1.20 * bmi + 0.23 * age - 10.8 * (isMale ? 1 : 0) - 5.4)
        .clamp(5.0, 52.0);
    final lbm = (isMale
            ? (0.407 * _weightKg + 0.267 * _heightCm - 19.2)
            : (0.252 * _weightKg + 0.473 * _heightCm - 48.3))
        .clamp(_weightKg * 0.42, _weightKg * 0.90);
    final musclePct = ((lbm / _weightKg) * 53.0).clamp(22.0, 52.0);

    return Container(
      decoration: BoxDecoration(
        color: HFColors.backgroundOf(context),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: HFColors.textSecondaryOf(context)
                        .withValues(alpha: 0.35),
                    borderRadius: HFRadius.full,
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Tính chỉ số BMI & Cơ thể',
                      style: HFTypography.heading(context),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              HFElevatedCard(
                radius: HFRadius.lg,
                padding: const EdgeInsets.all(18),
                child: Row(
                  children: [
                    HFCircularMetric(
                      value: bmi,
                      target: 30,
                      valueText: bmi.toStringAsFixed(1),
                      unit: 'BMI',
                      label: '',
                      color: color,
                      size: 98,
                      strokeWidth: 9,
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: color.withValues(alpha: 0.14),
                              borderRadius: HFRadius.full,
                            ),
                            child: Text(
                              status.label,
                              style: TextStyle(
                                fontFamily: HFTypography.fontFamily,
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                color: color,
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          if (normalWeight != null)
                            Text(
                              'Cân nặng khuyến nghị:\n${normalWeight.min!.toStringAsFixed(1)} – ${normalWeight.max!.toStringAsFixed(1)} kg',
                              style: HFTypography.caption(
                                context,
                                color: HFColors.textPrimaryOf(context),
                              ).copyWith(height: 1.4),
                            ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 10,
                            children: [
                              Text(
                                'Mỡ ước tính: ${bodyFat.toStringAsFixed(1)}%',
                                style: HFTypography.caption(context),
                              ),
                              Text(
                                'Cơ ước tính: ${musclePct.toStringAsFixed(1)}%',
                                style: HFTypography.caption(context),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              HFElevatedCard(
                radius: HFRadius.lg,
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Chiều cao', style: HFTypography.bodyMedium(context)),
                        Text(
                          '${_heightCm.round()} cm',
                          style: HFTypography.numericMedium(
                            context,
                            color: HFColors.primaryOf(context),
                          ),
                        ),
                      ],
                    ),
                    Slider(
                      value: _heightCm,
                      min: 100,
                      max: 230,
                      divisions: 130,
                      activeColor: HFColors.primary,
                      onChanged: (v) => setState(() => _heightCm = v),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Cân nặng', style: HFTypography.bodyMedium(context)),
                        Text(
                          '${_weightKg.toStringAsFixed(1)} kg',
                          style: HFTypography.numericMedium(
                            context,
                            color: HFColors.primaryOf(context),
                          ),
                        ),
                      ],
                    ),
                    Slider(
                      value: _weightKg,
                      min: 25,
                      max: 200,
                      divisions: 350,
                      activeColor: HFColors.primary,
                      onChanged: (v) => setState(() => _weightKg = v),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              HFPrimaryButton(
                label: 'Lưu chiều cao & cân nặng',
                icon: Icons.check_rounded,
                expand: true,
                isLoading: _saving,
                onPressed: _save,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
