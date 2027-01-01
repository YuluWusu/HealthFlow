import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/auth_scope.dart';
import '../data/exercise_catalog_source.dart';
import '../data/leverage_progression_graph.dart';
import '../design_system/design_system.dart';
import '../theme/app_theme.dart';
import 'exercise_detail_sheet.dart';

/// Mở Bộ công cụ Mô phỏng Đòn bẩy Cơ thể & Quy đổi Sức mạnh Tạ đeo (1RM).
Future<void> showCalisthenicsToolkitSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (_) => const CalisthenicsToolkitSheet(),
  );
}

class CalisthenicsToolkitSheet extends StatefulWidget {
  const CalisthenicsToolkitSheet({super.key});

  @override
  State<CalisthenicsToolkitSheet> createState() =>
      _CalisthenicsToolkitSheetState();
}

class _CalisthenicsToolkitSheetState extends State<CalisthenicsToolkitSheet> {
  int _tab = 0; // 0: Mô phỏng Đòn bẩy | 1: Tính 1RM & Quy đổi Skill
  double _heightCm = 172;
  double _weightKg = 68;
  double _addedKg = 15;
  int _reps = 5;
  bool _isPull = true; // true: Pull-Up, false: Parallel Dip
  bool _initializedFromUser = false;

  static const List<String> _benchmarkIds = [
    'full_planche',
    'full_front_lever',
    'strict_pullup',
    'wall_hspu',
    'lsit_hold',
    'nordic_hamstring_curl',
  ];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initializedFromUser) {
      _initializedFromUser = true;
      final user = AuthScope.maybeOf(context, listen: false)?.currentUser;
      if (user != null && user.heightCm >= 140) {
        _heightCm = user.heightCm.clamp(145.0, 200.0);
      }
      if (user != null && user.weightKg >= 35) {
        _weightKg = user.weightKg.clamp(40.0, 120.0);
      }
    }
  }

  /// Tính tổng tải 1RM theo Brzycki (<=6 reps) hoặc Epley (>6 reps).
  double _computeTotal1Rm() {
    final totalLoad = _weightKg + _addedKg;
    if (_reps <= 1) return totalLoad;
    if (_reps <= 6) {
      return totalLoad * (36.0 / (37.0 - _reps));
    }
    return totalLoad * (1.0 + _reps / 30.0);
  }

  List<String> _equivalentUnlockIds(double addedRatioPercent) {
    if (_isPull) {
      if (addedRatioPercent >= 70) {
        return ['full_front_lever', 'assisted_oap', 'one_arm_pullup'];
      }
      if (addedRatioPercent >= 45) {
        return ['bar_muscle_up', 'straddle_front_lever', 'archer_pullup'];
      }
      if (addedRatioPercent >= 25) {
        return ['chest_to_bar_pullup', 'tuck_front_lever', 'adv_tuck_front_lever'];
      }
      return ['strict_pullup', 'lsit_pullup'];
    } else {
      if (addedRatioPercent >= 80) {
        return ['straddle_planche', 'ninety_degree_pushup', 'freestanding_hspu'];
      }
      if (addedRatioPercent >= 50) {
        return ['tuck_planche_hold', 'adv_tuck_planche_hold', 'wall_hspu'];
      }
      if (addedRatioPercent >= 25) {
        return ['pseudo_planche_pushup', 'ring_dip', 'elevated_pike_pushup'];
      }
      return ['parallel_bar_dip', 'planche_lean_hold'];
    }
  }

  @override
  Widget build(BuildContext context) {
    final surface = AppTheme.surfaceOf(context);
    final bg = AppTheme.backgroundOf(context);
    final textPrimary = AppTheme.textPrimaryOf(context);
    final textSecondary = AppTheme.textSecondaryOf(context);

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.88,
      ),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: Column(
        children: [
          const SizedBox(height: 10),
          Container(
            width: 42,
            height: 4,
            decoration: BoxDecoration(
              color: textSecondary.withValues(alpha: 0.3),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 12, 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Công cụ Đòn bẩy & Tạ 1RM',
                    style: TextStyle(
                      fontSize: 18.5,
                      fontWeight: FontWeight.w800,
                      color: textPrimary,
                    ),
                  ),
                ),
                IconButton(
                  icon: Icon(Icons.close_rounded, color: textSecondary),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            child: Row(
              children: [
                Expanded(
                  child: _tabBtn(
                    index: 0,
                    label: 'Đòn bẩy cơ thể',
                    bg: bg,
                    textPrimary: textPrimary,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _tabBtn(
                    index: 1,
                    label: 'Tính 1RM & Quy đổi',
                    bg: bg,
                    textPrimary: textPrimary,
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: _tab == 0
                ? _buildBodyLeverageTab(context, bg, textPrimary, textSecondary)
                : _buildWeighted1RmTab(context, bg, textPrimary, textSecondary),
          ),
        ],
      ),
    );
  }

  Widget _tabBtn({
    required int index,
    required String label,
    required Color bg,
    required Color textPrimary,
  }) {
    final active = _tab == index;
    return InkWell(
      key: ValueKey('toolkit_tab_$index'),
      borderRadius: BorderRadius.circular(13),
      onTap: () {
        HapticFeedback.selectionClick();
        setState(() => _tab = index);
      },
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: active ? HFColors.primary : bg,
          borderRadius: BorderRadius.circular(13),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w800,
            color: active ? Colors.white : textPrimary,
          ),
        ),
      ),
    );
  }

  Widget _buildBodyLeverageTab(
    BuildContext context,
    Color bg,
    Color textPrimary,
    Color textSecondary,
  ) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Column(
            children: [
              _sliderRow(
                label: 'Chiều cao',
                valueLabel: '${_heightCm.round()} cm',
                value: _heightCm,
                min: 145,
                max: 200,
                divisions: 55,
                textPrimary: textPrimary,
                onChanged: (v) => setState(() => _heightCm = v),
              ),
              _sliderRow(
                label: 'Cân nặng',
                valueLabel: '${_weightKg.round()} kg',
                value: _weightKg,
                min: 40,
                max: 120,
                divisions: 80,
                textPrimary: textPrimary,
                onChanged: (v) => setState(() => _weightKg = v),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Text(
          'Độ khó thực tế theo tỷ lệ cơ thể của bạn',
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w800,
            color: textPrimary,
          ),
        ),
        const SizedBox(height: 8),
        for (final id in _benchmarkIds)
          Builder(
            builder: (context) {
              final ex = ExerciseCatalogSource.instance.byId(id);
              if (ex == null) return const SizedBox.shrink();
              final meta = LeverageProgressionGraph.metaFor(ex);
              final assess = meta.assessFor(
                heightCm: _heightCm,
                weightKg: _weightKg,
              );
              final color = Color(assess.effectiveGrade.colorValue);
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: InkWell(
                  borderRadius: BorderRadius.circular(15),
                  onTap: () => showExerciseDetailSheet(
                    context,
                    exercise: ex,
                    userWeightKg: _weightKg,
                  ),
                  child: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: bg,
                      borderRadius: BorderRadius.circular(15),
                    ),
                    child: Row(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: Image.asset(
                            ex.imageAsset,
                            width: 44,
                            height: 44,
                            cacheWidth: 120,
                            fit: BoxFit.cover,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                ex.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                  color: textPrimary,
                                ),
                              ),
                              Text(
                                'Chuẩn ${meta.grade.label} → Thực tế ${assess.effectiveGrade.label} (${assess.formattedDelta} tải)',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: color.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(9),
                          ),
                          child: Text(
                            assess.effectiveGrade.label,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w900,
                              color: color,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
      ],
    );
  }

  Widget _buildWeighted1RmTab(
    BuildContext context,
    Color bg,
    Color textPrimary,
    Color textSecondary,
  ) {
    final total1Rm = _computeTotal1Rm();
    final added1Rm = (total1Rm - _weightKg).clamp(0.0, 250.0);
    final addedPct = (_weightKg > 0 ? (added1Rm / _weightKg) * 100.0 : 0.0);
    final unlockIds = _equivalentUnlockIds(addedPct);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        Row(
          children: [
            Expanded(
              child: ChoiceChip(
                label: const Center(child: Text('Kéo xà + Tạ')),
                selected: _isPull,
                selectedColor: HFColors.primary,
                labelStyle: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: _isPull ? Colors.white : textPrimary,
                ),
                showCheckmark: false,
                onSelected: (_) => setState(() => _isPull = true),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: ChoiceChip(
                label: const Center(child: Text('Xà kép Dip + Tạ')),
                selected: !_isPull,
                selectedColor: HFColors.primary,
                labelStyle: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: !_isPull ? Colors.white : textPrimary,
                ),
                showCheckmark: false,
                onSelected: (_) => setState(() => _isPull = false),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Column(
            children: [
              _sliderRow(
                label: 'Cân nặng',
                valueLabel: '${_weightKg.round()} kg',
                value: _weightKg,
                min: 40,
                max: 120,
                divisions: 80,
                textPrimary: textPrimary,
                onChanged: (v) => setState(() => _weightKg = v),
              ),
              _sliderRow(
                label: 'Tạ đeo thêm',
                valueLabel: '+${_addedKg.round()} kg',
                value: _addedKg,
                min: 0,
                max: 70,
                divisions: 70,
                textPrimary: textPrimary,
                onChanged: (v) => setState(() => _addedKg = v),
              ),
              _sliderRow(
                label: 'Số lần lặp (Reps)',
                valueLabel: '$_reps cái',
                value: _reps.toDouble(),
                min: 1,
                max: 15,
                divisions: 14,
                textPrimary: textPrimary,
                onChanged: (v) => setState(() => _reps = v.round()),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [HFColors.deepEmerald, HFColors.primary],
            ),
            borderRadius: BorderRadius.circular(18),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _metricCol('1RM Tạ đeo', '+${added1Rm.toStringAsFixed(1)} kg'),
              _metricCol('Tổng tải 1RM', '${total1Rm.toStringAsFixed(0)} kg'),
              _metricCol('Tỷ lệ / Cơ thể', '+${addedPct.round()}% BW'),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Text(
          'Kỹ năng tương đương sức mạnh này',
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w800,
            color: textPrimary,
          ),
        ),
        const SizedBox(height: 8),
        for (final id in unlockIds)
          Builder(
            builder: (context) {
              final ex = ExerciseCatalogSource.instance.byId(id);
              if (ex == null) return const SizedBox.shrink();
              final meta = LeverageProgressionGraph.metaFor(ex);
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () => showExerciseDetailSheet(
                    context,
                    exercise: ex,
                    userWeightKg: _weightKg,
                  ),
                  child: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: bg,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: Image.asset(
                            ex.imageAsset,
                            width: 42,
                            height: 42,
                            cacheWidth: 120,
                            fit: BoxFit.cover,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                ex.name,
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                  color: textPrimary,
                                ),
                              ),
                              Text(
                                'Hạng ${meta.grade.label} · ${meta.targetStandard}',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Icon(Icons.chevron_right_rounded, color: textSecondary),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
      ],
    );
  }

  Widget _sliderRow({
    required String label,
    required String valueLabel,
    required double value,
    required double min,
    required double max,
    required int divisions,
    required Color textPrimary,
    required ValueChanged<double> onChanged,
  }) {
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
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
              valueLabel,
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w800,
                color: HFColors.primary,
              ),
            ),
          ],
        ),
        SliderTheme(
          data: SliderTheme.of(context).copyWith(
            trackHeight: 4,
            overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
          ),
          child: Slider(
            value: value,
            min: min,
            max: max,
            divisions: divisions,
            activeColor: HFColors.primary,
            onChanged: onChanged,
          ),
        ),
      ],
    );
  }

  Widget _metricCol(String label, String val) {
    return Column(
      children: [
        Text(
          val,
          style: const TextStyle(
            fontSize: 16.5,
            fontWeight: FontWeight.w900,
            color: Colors.white,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: TextStyle(
            fontSize: 11,
            color: Colors.white.withValues(alpha: 0.85),
          ),
        ),
      ],
    );
  }
}
