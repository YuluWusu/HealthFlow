import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show FilteringTextInputFormatter;

import '../data/auth_scope.dart';
import '../data/nutrition_repository.dart';
import '../models/nutrition_goals.dart';
import '../theme/app_theme.dart';

/// Bảng màu nội bộ đồng bộ Design System Home v2.4.0 (Premium Emerald Glassmorphism).
class _GoalPalette {
  const _GoalPalette._();

  static const Color bg = Color(0xFFF1F7F4);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color border = Color(0xFFE2EFE9);
  static const Color mint = Color(0xFFEAF7F1);
  static const Color emerald = Color(0xFF10B981);
  static const Color emeraldPrimary = AppTheme.primary;
  static const Color teal = Color(0xFF0D9488);

  static const Color protein = Color(0xFF10B981);
  static const Color proteinTint = Color(0xFFE6F7EF);
  static const Color carbs = Color(0xFF0EA5E9);
  static const Color carbsTint = Color(0xFFE6F4FE);
  static const Color fat = Color(0xFFF59E0B);
  static const Color fatTint = Color(0xFFFEF3E2);

  static const Color danger = Color(0xFFEF4444);
  static const Color dangerTint = Color(0xFFFEE2E2);
  static const Color textPrimary = Color(0xFF0F241D);
  static const Color textSecondary = Color(0xFF5F736B);
}

/// Bảng chọn chế độ ăn theo mục tiêu (giảm cân, tăng cơ, eat clean...) và tự
/// đặt mục tiêu macro theo % hoặc theo gram.
Future<void> showNutritionGoalSheet(
  BuildContext context,
  NutritionRepository nutrition,
) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (_) => NutritionGoalSheet(nutrition: nutrition),
  );
}

class NutritionGoalSheet extends StatefulWidget {
  const NutritionGoalSheet({super.key, required this.nutrition});

  final NutritionRepository nutrition;

  @override
  State<NutritionGoalSheet> createState() => _NutritionGoalSheetState();
}

class _NutritionGoalSheetState extends State<NutritionGoalSheet> {
  late DietMode _mode;
  late bool _custom;
  late bool _byPercent;
  final _protein = TextEditingController();
  final _carbs = TextEditingController();
  final _fat = TextEditingController();
  String? _error;
  bool _busy = false;

  NutritionRepository get _n => widget.nutrition;
  int get _kcal => _n.summary.calorieGoal;

  @override
  void initState() {
    super.initState();
    final healthGoal =
        AuthScope.of(context, listen: false).currentUser?.healthGoal ??
            'Giữ dáng';
    _mode = _n.effectiveDietMode(healthGoal);
    final config = _n.macroConfig;
    _custom = config != null;
    _byPercent = config?.byPercent ?? true;
    if (config != null) {
      _fill(config.protein, config.carbs, config.fat);
    } else {
      _fillFromMode();
    }
  }

  @override
  void dispose() {
    _protein.dispose();
    _carbs.dispose();
    _fat.dispose();
    super.dispose();
  }

  static String _fmt(double v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);

  void _fill(double p, double c, double f) {
    _protein.text = _fmt(p);
    _carbs.text = _fmt(c);
    _fat.text = _fmt(f);
  }

  /// Điền ô nhập theo tỉ lệ của chế độ ăn (đổi ra gram nếu đang nhập gram).
  void _fillFromMode() {
    if (_byPercent) {
      _fill(
        _mode.proteinPct.toDouble(),
        _mode.carbsPct.toDouble(),
        _mode.fatPct.toDouble(),
      );
    } else {
      final t = resolveMacroTargets(calorieGoal: _kcal, mode: _mode);
      _fill(t.proteinG.toDouble(), t.carbsG.toDouble(), t.fatG.toDouble());
    }
  }

  double? _parse(TextEditingController c) =>
      double.tryParse(c.text.trim().replaceAll(',', '.'));

  void _toast(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          content: Text(text),
        ),
      );
  }

  Future<void> _selectMode(DietMode mode) async {
    setState(() {
      _mode = mode;
      _custom = false;
      _error = null;
      _fillFromMode();
    });
    // Chọn chế độ thì macro quay về tỉ lệ của chế độ đó.
    await _n.setMacroConfig(null);
    await _n.setDietMode(mode);
  }

  void _switchUnit(bool byPercent) {
    if (byPercent == _byPercent) return;
    final p = _parse(_protein) ?? 0;
    final c = _parse(_carbs) ?? 0;
    final f = _parse(_fat) ?? 0;
    final kcal = _kcal.toDouble();
    setState(() {
      _error = null;
      if (byPercent) {
        // gram -> % năng lượng
        _fill(
          kcal > 0 ? (p * 4 / kcal * 100).roundToDouble() : 0,
          kcal > 0 ? (c * 4 / kcal * 100).roundToDouble() : 0,
          kcal > 0 ? (f * 9 / kcal * 100).roundToDouble() : 0,
        );
      } else {
        // % năng lượng -> gram
        _fill(
          (kcal * p / 100 / 4).roundToDouble(),
          (kcal * c / 100 / 4).roundToDouble(),
          (kcal * f / 100 / 9).roundToDouble(),
        );
      }
      _byPercent = byPercent;
    });
  }

  Future<void> _saveMacros() async {
    final p = _parse(_protein);
    final c = _parse(_carbs);
    final f = _parse(_fat);
    if (p == null || c == null || f == null || p < 0 || c < 0 || f < 0) {
      setState(() => _error = 'Hãy nhập đủ ba số hợp lệ.');
      return;
    }
    if (_byPercent) {
      if ((p + c + f - 100).abs() > 0.5) {
        setState(() => _error =
            'Tổng ba tỉ lệ phải bằng 100% (hiện ${_fmt(p + c + f)}%).');
        return;
      }
    } else if (p + c + f <= 0) {
      setState(() => _error = 'Hãy nhập số gram lớn hơn 0.');
      return;
    } else {
      final totalKcal = (p * 4 + c * 4 + f * 9).round();
      if (totalKcal < 800 || totalKcal > 6000) {
        setState(
          () => _error =
              'Tổng năng lượng từ macro ($totalKcal kcal) phải nằm trong khoảng 800 – 6.000 kcal/ngày.',
        );
        return;
      }
    }
    setState(() {
      _error = null;
      _busy = true;
    });
    await _n.setMacroConfig(
      MacroGoalConfig(byPercent: _byPercent, protein: p, carbs: c, fat: f),
    );
    if (!mounted) return;
    setState(() {
      _busy = false;
      _custom = true;
    });
    _toast('Đã lưu mục tiêu macro của bạn.');
  }

  Future<void> _resetMacros() async {
    await _n.setMacroConfig(null);
    if (!mounted) return;
    setState(() {
      _custom = false;
      _error = null;
      _fillFromMode();
    });
    _toast('Đã dùng tỉ lệ macro theo chế độ ${_mode.label.toLowerCase()}.');
  }

  /// Áp dụng chế độ + calo gợi ý vào hồ sơ (cùng nơi với màn hình Mục tiêu
  /// sức khỏe), nên hai màn hình luôn khớp nhau.
  Future<void> _applyToProfile(int suggested) async {
    final auth = AuthScope.of(context, listen: false);
    final user = auth.currentUser;
    if (user == null) return;
    setState(() => _busy = true);
    try {
      await auth.updateProfile(
        dailyCalorieGoal: suggested,
        healthGoal: _mode.healthGoal,
      );
      // Chế độ riêng (vd. Eat clean) giữ nguyên dù hồ sơ ghi "Giữ dáng".
      await _n.setDietMode(_mode);
      await _n.loadDay(userId: user.id, calorieGoal: suggested);
      if (mounted) {
        _toast(
            'Đã đặt mục tiêu $suggested kcal/ngày cho chế độ ${_mode.label}.');
      }
    } catch (_) {
      if (mounted) _toast('Không cập nhật được hồ sơ. Vui lòng thử lại.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Giá trị xem trước trực tiếp cho vòng Donut.
  _MacroPreview _computePreview() {
    final pRaw = math.max(0.0, _parse(_protein) ?? 0);
    final cRaw = math.max(0.0, _parse(_carbs) ?? 0);
    final fRaw = math.max(0.0, _parse(_fat) ?? 0);
    if (_byPercent) {
      final sumPct = pRaw + cRaw + fRaw;
      final g = resolveMacroTargets(
        calorieGoal: _kcal,
        mode: _mode,
        custom: MacroGoalConfig(
          byPercent: true,
          protein: pRaw,
          carbs: cRaw,
          fat: fRaw,
        ),
      );
      return _MacroPreview(
        proteinPct: pRaw,
        carbsPct: cRaw,
        fatPct: fRaw,
        proteinG: g.proteinG,
        carbsG: g.carbsG,
        fatG: g.fatG,
        displayKcal: _kcal,
        sumPercent: sumPct,
        isBalanced: (sumPct - 100).abs() <= 0.5,
        byPercent: true,
      );
    } else {
      final pKcal = pRaw * 4;
      final cKcal = cRaw * 4;
      final fKcal = fRaw * 9;
      final totalKcal = pKcal + cKcal + fKcal;
      final pPct = totalKcal > 0 ? pKcal / totalKcal * 100 : 0.0;
      final cPct = totalKcal > 0 ? cKcal / totalKcal * 100 : 0.0;
      final fPct = totalKcal > 0 ? fKcal / totalKcal * 100 : 0.0;
      return _MacroPreview(
        proteinPct: pPct,
        carbsPct: cPct,
        fatPct: fPct,
        proteinG: pRaw.round(),
        carbsG: cRaw.round(),
        fatG: fRaw.round(),
        displayKcal: totalKcal.round(),
        sumPercent: totalKcal > 0 ? 100 : 0,
        isBalanced: totalKcal >= 800 && totalKcal <= 6000,
        byPercent: false,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = AppTheme.isDark(context);
    final user = AuthScope.of(context, listen: false).currentUser;
    final suggested = user == null
        ? null
        : suggestedCalorieGoal(
            mode: _mode,
            weightKg: user.weightKg,
            heightCm: user.heightCm,
            gender: user.gender,
          );
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final preview = _computePreview();

    final sheetBg = isDark ? AppTheme.darkBackground : _GoalPalette.bg;
    final cardBg = isDark ? AppTheme.darkSurface : _GoalPalette.surface;
    final cardBorder = isDark
        ? Colors.white.withValues(alpha: 0.10)
        : _GoalPalette.border;
    final textPrimary =
        isDark ? AppTheme.darkTextPrimary : _GoalPalette.textPrimary;
    final textSecondary =
        isDark ? AppTheme.darkTextSecondary : _GoalPalette.textSecondary;

    return Container(
      decoration: BoxDecoration(
        color: sheetBg,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      padding: EdgeInsets.fromLTRB(18, 10, 18, 18 + bottomInset),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 42,
                  height: 4.5,
                  decoration: BoxDecoration(
                    color: textSecondary.withValues(alpha: 0.25),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              // Header
              Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [_GoalPalette.emerald, _GoalPalette.teal],
                      ),
                      borderRadius: BorderRadius.circular(14),
                      boxShadow: [
                        BoxShadow(
                          color: _GoalPalette.emerald.withValues(alpha: 0.26),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: const Icon(
                      Icons.track_changes_rounded,
                      color: Colors.white,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Mục tiêu & chế độ ăn',
                          style: TextStyle(
                            fontSize: 18.5,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.3,
                            color: textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Mục tiêu hiện tại: $_kcal kcal/ngày',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w500,
                            color: textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Material(
                    color: cardBg,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: BorderSide(color: cardBorder),
                    ),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => Navigator.of(context).maybePop(),
                      child: SizedBox(
                        width: 36,
                        height: 36,
                        child: Icon(
                          Icons.close_rounded,
                          size: 18,
                          color: textSecondary,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Live Donut Preview Card
              _MacroDonutPreviewCard(
                preview: preview,
                mode: _mode,
                isCustom: _custom,
                isDark: isDark,
              ),
              const SizedBox(height: 16),

              Padding(
                padding: const EdgeInsets.only(left: 2, bottom: 8),
                child: Text(
                  'Chọn chế độ ăn',
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                    color: textPrimary,
                  ),
                ),
              ),
              for (final mode in DietMode.values)
                _ModeTile(
                  mode: mode,
                  selected: mode == _mode,
                  isDark: isDark,
                  onTap: () => _selectMode(mode),
                ),

              if (suggested != null) ...[
                const SizedBox(height: 4),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: isDark
                          ? [
                              _GoalPalette.emerald.withValues(alpha: 0.18),
                              _GoalPalette.teal.withValues(alpha: 0.10),
                            ]
                          : const [
                              Color(0xFFEAF7F1),
                              Color(0xFFE2F5EC),
                            ],
                    ),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: _GoalPalette.emerald.withValues(alpha: 0.28),
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: _GoalPalette.emerald.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(11),
                        ),
                        child: const Icon(
                          Icons.auto_awesome_rounded,
                          color: _GoalPalette.emeraldPrimary,
                          size: 19,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Gợi ý cho chế độ ${_mode.label.toLowerCase()}: '
                          '$suggested kcal/ngày (tính từ chiều cao, cân nặng '
                          'trong hồ sơ).',
                          style: TextStyle(
                            fontSize: 12,
                            height: 1.35,
                            fontWeight: FontWeight.w500,
                            color: textPrimary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      FilledButton(
                        onPressed:
                            _busy ? null : () => _applyToProfile(suggested),
                        style: FilledButton.styleFrom(
                          backgroundColor: _GoalPalette.emeraldPrimary,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(13),
                          ),
                          visualDensity: VisualDensity.compact,
                        ),
                        child: const Text(
                          'Áp dụng',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 12.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 16),

              // Custom macro editor card
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: cardBorder),
                  boxShadow: isDark
                      ? null
                      : [
                          BoxShadow(
                            color: const Color(0xFF0F241D)
                                .withValues(alpha: 0.045),
                            blurRadius: 16,
                            offset: const Offset(0, 6),
                          ),
                        ],
                ),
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
                                'Tự đặt macro',
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                  color: textPrimary,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                _custom
                                    ? 'Đang dùng tùy chỉnh'
                                    : 'Theo chế độ ${_mode.label}',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        _UnitToggle(
                          byPercent: _byPercent,
                          isDark: isDark,
                          onChanged: _switchUnit,
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: _macroField(
                            label: 'Đạm',
                            controller: _protein,
                            color: _GoalPalette.protein,
                            tint: _GoalPalette.proteinTint,
                            isDark: isDark,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _macroField(
                            label: 'Carb',
                            controller: _carbs,
                            color: _GoalPalette.carbs,
                            tint: _GoalPalette.carbsTint,
                            isDark: isDark,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _macroField(
                            label: 'Béo',
                            controller: _fat,
                            color: _GoalPalette.fat,
                            tint: _GoalPalette.fatTint,
                            isDark: isDark,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      _hint(),
                      style: TextStyle(
                        fontSize: 11.5,
                        height: 1.35,
                        fontWeight: FontWeight.w500,
                        color: textSecondary,
                      ),
                    ),
                    if (_error != null) ...[
                      const SizedBox(height: 8),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 11,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: isDark
                              ? _GoalPalette.danger.withValues(alpha: 0.16)
                              : _GoalPalette.dangerTint,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: _GoalPalette.danger.withValues(alpha: 0.30),
                          ),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.error_outline_rounded,
                              size: 16,
                              color: _GoalPalette.danger,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                _error!,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: _GoalPalette.danger,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: SizedBox(
                            height: 46,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(15),
                                gradient: _busy
                                    ? null
                                    : const LinearGradient(
                                        colors: [
                                          _GoalPalette.emeraldPrimary,
                                          _GoalPalette.emerald,
                                        ],
                                      ),
                                color: _busy
                                    ? _GoalPalette.emerald
                                        .withValues(alpha: 0.45)
                                    : null,
                                boxShadow: _busy
                                    ? null
                                    : [
                                        BoxShadow(
                                          color: _GoalPalette.emerald
                                              .withValues(alpha: 0.28),
                                          blurRadius: 12,
                                          offset: const Offset(0, 5),
                                        ),
                                      ],
                              ),
                              child: Material(
                                color: Colors.transparent,
                                borderRadius: BorderRadius.circular(15),
                                child: InkWell(
                                  onTap: _busy ? null : _saveMacros,
                                  borderRadius: BorderRadius.circular(15),
                                  child: const Center(
                                    child: Text(
                                      'Lưu macro',
                                      style: TextStyle(
                                        fontSize: 14.5,
                                        fontWeight: FontWeight.w800,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        if (_custom) ...[
                          const SizedBox(width: 10),
                          OutlinedButton(
                            onPressed: _busy ? null : _resetMacros,
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size(0, 46),
                              foregroundColor: textSecondary,
                              side: BorderSide(color: cardBorder),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(15),
                              ),
                            ),
                            child: const Text(
                              'Dùng theo chế độ',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 12.5,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Dòng gợi ý dưới ô nhập: tổng % hoặc quy đổi ra calo.
  String _hint() {
    final p = _parse(_protein) ?? 0;
    final c = _parse(_carbs) ?? 0;
    final f = _parse(_fat) ?? 0;
    if (_byPercent) {
      final total = p + c + f;
      final g = resolveMacroTargets(
        calorieGoal: _kcal,
        mode: _mode,
        custom: MacroGoalConfig(byPercent: true, protein: p, carbs: c, fat: f),
      );
      return 'Tổng ${_fmt(total)}% (cần 100%) · ≈ ${g.proteinG} g đạm, '
          '${g.carbsG} g carb, ${g.fatG} g béo';
    }
    final kcal = (p * 4 + c * 4 + f * 9).round();
    return '≈ $kcal kcal từ macro (mục tiêu $_kcal kcal)';
  }

  Widget _macroField({
    required String label,
    required TextEditingController controller,
    required Color color,
    required Color tint,
    required bool isDark,
  }) {
    final fillColor = isDark
        ? AppTheme.darkSurfaceElevated
        : tint.withValues(alpha: 0.42);
    final borderColor = isDark
        ? color.withValues(alpha: 0.32)
        : color.withValues(alpha: 0.28);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 5),
          child: Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              ),
              const SizedBox(width: 5),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: isDark ? AppTheme.darkTextPrimary : _GoalPalette.textPrimary,
                ),
              ),
            ],
          ),
        ),
        TextField(
          controller: controller,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
          ],
          onChanged: (_) => setState(() => _error = null),
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w800,
            color: isDark ? AppTheme.darkTextPrimary : _GoalPalette.textPrimary,
          ),
          decoration: InputDecoration(
            suffixText: _byPercent ? '%' : 'g',
            suffixStyle: TextStyle(
              fontWeight: FontWeight.w700,
              color: color,
            ),
            isDense: true,
            filled: true,
            fillColor: fillColor,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 11,
              vertical: 12,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(color: borderColor),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(color: borderColor),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(color: color, width: 1.6),
            ),
          ),
        ),
      ],
    );
  }
}

class _MacroPreview {
  const _MacroPreview({
    required this.proteinPct,
    required this.carbsPct,
    required this.fatPct,
    required this.proteinG,
    required this.carbsG,
    required this.fatG,
    required this.displayKcal,
    required this.sumPercent,
    required this.isBalanced,
    required this.byPercent,
  });

  final double proteinPct;
  final double carbsPct;
  final double fatPct;
  final int proteinG;
  final int carbsG;
  final int fatG;
  final int displayKcal;
  final double sumPercent;
  final bool isBalanced;
  final bool byPercent;
}

/// Thẻ xem trước Donut động: hiển thị Protein (Xanh lá) · Carb (Xanh dương) · Fat (Cam).
class _MacroDonutPreviewCard extends StatelessWidget {
  const _MacroDonutPreviewCard({
    required this.preview,
    required this.mode,
    required this.isCustom,
    required this.isDark,
  });

  final _MacroPreview preview;
  final DietMode mode;
  final bool isCustom;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    final disableAnim = MediaQuery.disableAnimationsOf(context);
    final cardBg = isDark ? AppTheme.darkSurface : _GoalPalette.surface;
    final cardBorder = isDark
        ? Colors.white.withValues(alpha: 0.10)
        : _GoalPalette.border;
    final textPrimary =
        isDark ? AppTheme.darkTextPrimary : _GoalPalette.textPrimary;
    final textSecondary =
        isDark ? AppTheme.darkTextSecondary : _GoalPalette.textSecondary;

    final pSum = preview.proteinPct + preview.carbsPct + preview.fatPct;
    final normP = pSum > 0 ? preview.proteinPct / pSum : 0.0;
    final normC = pSum > 0 ? preview.carbsPct / pSum : 0.0;
    final normF = pSum > 0 ? preview.fatPct / pSum : 0.0;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: cardBorder),
        boxShadow: isDark
            ? null
            : [
                BoxShadow(
                  color: const Color(0xFF0F241D).withValues(alpha: 0.05),
                  blurRadius: 18,
                  offset: const Offset(0, 6),
                ),
              ],
      ),
      child: Row(
        children: [
          // Vòng Donut với hoạt ảnh hữu hạn mượt mà.
          SizedBox(
            width: 112,
            height: 112,
            child: TweenAnimationBuilder<double>(
              tween: Tween<double>(end: normP),
              duration: disableAnim
                  ? Duration.zero
                  : const Duration(milliseconds: 420),
              curve: Curves.easeOutCubic,
              builder: (_, pVal, _) => TweenAnimationBuilder<double>(
                tween: Tween<double>(end: normC),
                duration: disableAnim
                    ? Duration.zero
                    : const Duration(milliseconds: 420),
                curve: Curves.easeOutCubic,
                builder: (_, cVal, _) => TweenAnimationBuilder<double>(
                  tween: Tween<double>(end: normF),
                  duration: disableAnim
                      ? Duration.zero
                      : const Duration(milliseconds: 420),
                  curve: Curves.easeOutCubic,
                  builder: (_, fVal, _) {
                    return CustomPaint(
                      painter: _MacroDonutPainter(
                        proteinShare: pVal,
                        carbsShare: cVal,
                        fatShare: fVal,
                        trackColor: isDark
                            ? Colors.white.withValues(alpha: 0.08)
                            : _GoalPalette.mint,
                      ),
                      child: Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              preview.byPercent && !preview.isBalanced
                                  ? '${preview.sumPercent.round()}%'
                                  : '${preview.displayKcal}',
                              style: TextStyle(
                                fontSize: 19,
                                fontWeight: FontWeight.w900,
                                letterSpacing: -0.5,
                                color: preview.isBalanced
                                    ? textPrimary
                                    : _GoalPalette.fat,
                              ),
                            ),
                            Text(
                              preview.byPercent && !preview.isBalanced
                                  ? 'tổng %'
                                  : 'kcal',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
          const SizedBox(width: 16),
          // Chú giải macro động
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        isCustom ? 'Tỉ lệ tùy chỉnh' : mode.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          color: textPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: preview.isBalanced
                            ? (isDark
                                ? _GoalPalette.emerald.withValues(alpha: 0.18)
                                : _GoalPalette.proteinTint)
                            : (isDark
                                ? _GoalPalette.fat.withValues(alpha: 0.18)
                                : _GoalPalette.fatTint),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        preview.byPercent
                            ? (preview.isBalanced ? '100%' : '≠100%')
                            : (preview.isBalanced ? 'Hợp lệ' : 'Kiểm tra'),
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          color: preview.isBalanced
                              ? _GoalPalette.emerald
                              : _GoalPalette.fat,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                _LegendRow(
                  label: 'Đạm',
                  grams: preview.proteinG,
                  pct: preview.proteinPct.round(),
                  color: _GoalPalette.protein,
                  tint: _GoalPalette.proteinTint,
                  isDark: isDark,
                ),
                const SizedBox(height: 7),
                _LegendRow(
                  label: 'Carb',
                  grams: preview.carbsG,
                  pct: preview.carbsPct.round(),
                  color: _GoalPalette.carbs,
                  tint: _GoalPalette.carbsTint,
                  isDark: isDark,
                ),
                const SizedBox(height: 7),
                _LegendRow(
                  label: 'Béo',
                  grams: preview.fatG,
                  pct: preview.fatPct.round(),
                  color: _GoalPalette.fat,
                  tint: _GoalPalette.fatTint,
                  isDark: isDark,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _LegendRow extends StatelessWidget {
  const _LegendRow({
    required this.label,
    required this.grams,
    required this.pct,
    required this.color,
    required this.tint,
    required this.isDark,
  });

  final String label;
  final int grams;
  final int pct;
  final Color color;
  final Color tint;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    final textPrimary =
        isDark ? AppTheme.darkTextPrimary : _GoalPalette.textPrimary;
    final textSecondary =
        isDark ? AppTheme.darkTextSecondary : _GoalPalette.textSecondary;

    return Row(
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 7),
        Text(
          label,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: textPrimary,
          ),
        ),
        const Spacer(),
        Text(
          '${grams}g',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: textSecondary,
          ),
        ),
        const SizedBox(width: 6),
        Container(
          constraints: const BoxConstraints(minWidth: 38),
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          decoration: BoxDecoration(
            color: isDark ? color.withValues(alpha: 0.18) : tint,
            borderRadius: BorderRadius.circular(8),
          ),
          alignment: Alignment.center,
          child: Text(
            '$pct%',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
        ),
      ],
    );
  }
}

class _MacroDonutPainter extends CustomPainter {
  _MacroDonutPainter({
    required this.proteinShare,
    required this.carbsShare,
    required this.fatShare,
    required this.trackColor,
  });

  final double proteinShare;
  final double carbsShare;
  final double fatShare;
  final Color trackColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    const strokeWidth = 14.0;
    final radius = size.width / 2 - strokeWidth / 2 - 2;
    final rect = Rect.fromCircle(center: center, radius: radius);

    // Track nền.
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..color = trackColor,
    );

    final segments = <(double, Color)>[
      (proteinShare, _GoalPalette.protein),
      (carbsShare, _GoalPalette.carbs),
      (fatShare, _GoalPalette.fat),
    ].where((s) => s.$1 > 0.002).toList();

    if (segments.isEmpty) return;

    final gap = segments.length > 1 ? 0.06 : 0.0;
    final total = segments.fold<double>(0, (sum, s) => sum + s.$1);
    double start = -math.pi / 2;

    for (final (rawValue, color) in segments) {
      final share = (rawValue / (total > 0 ? total : 1)).clamp(0.0, 1.0);
      final rawSweep = 2 * math.pi * share;
      final sweep = math.max(0.02, rawSweep - gap);
      canvas.drawArc(
        rect,
        start + gap / 2,
        sweep,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = strokeWidth
          ..strokeCap = StrokeCap.round
          ..color = color,
      );
      start += rawSweep;
    }
  }

  @override
  bool shouldRepaint(_MacroDonutPainter old) =>
      old.proteinShare != proteinShare ||
      old.carbsShare != carbsShare ||
      old.fatShare != fatShare ||
      old.trackColor != trackColor;
}

class _UnitToggle extends StatelessWidget {
  const _UnitToggle({
    required this.byPercent,
    required this.isDark,
    required this.onChanged,
  });

  final bool byPercent;
  final bool isDark;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(3.5),
      decoration: BoxDecoration(
        color: isDark ? AppTheme.darkSurfaceElevated : _GoalPalette.mint,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.08)
              : _GoalPalette.border,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _toggleItem(label: '%', selected: byPercent, value: true),
          _toggleItem(label: 'gram', selected: !byPercent, value: false),
        ],
      ),
    );
  }

  Widget _toggleItem({
    required String label,
    required bool selected,
    required bool value,
  }) {
    return GestureDetector(
      onTap: () => onChanged(value),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6.5),
        decoration: BoxDecoration(
          color: selected ? _GoalPalette.emeraldPrimary : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: selected
                ? Colors.white
                : (isDark
                    ? AppTheme.darkTextSecondary
                    : _GoalPalette.textSecondary),
          ),
        ),
      ),
    );
  }
}

class _ModeTile extends StatelessWidget {
  const _ModeTile({
    required this.mode,
    required this.selected,
    required this.isDark,
    required this.onTap,
  });

  final DietMode mode;
  final bool selected;
  final bool isDark;
  final VoidCallback onTap;

  IconData _modeIcon(DietMode m) {
    switch (m) {
      case DietMode.loseWeight:
        return Icons.local_fire_department_rounded;
      case DietMode.maintain:
        return Icons.balance_rounded;
      case DietMode.gainMuscle:
        return Icons.fitness_center_rounded;
      case DietMode.gainWeight:
        return Icons.trending_up_rounded;
      case DietMode.eatClean:
        return Icons.eco_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    final bg = selected
        ? (isDark
            ? _GoalPalette.emerald.withValues(alpha: 0.14)
            : _GoalPalette.mint)
        : (isDark ? AppTheme.darkSurface : _GoalPalette.surface);
    final borderColor = selected
        ? _GoalPalette.emerald
        : (isDark
            ? Colors.white.withValues(alpha: 0.08)
            : _GoalPalette.border);
    final textPrimary =
        isDark ? AppTheme.darkTextPrimary : _GoalPalette.textPrimary;
    final textSecondary =
        isDark ? AppTheme.darkTextSecondary : _GoalPalette.textSecondary;

    return Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOutCubic,
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: borderColor,
            width: selected ? 1.6 : 1.0,
          ),
          boxShadow: selected && !isDark
              ? [
                  BoxShadow(
                    color: _GoalPalette.emerald.withValues(alpha: 0.12),
                    blurRadius: 14,
                    offset: const Offset(0, 5),
                  ),
                ]
              : null,
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(20),
          child: InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(13),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: selected
                          ? _GoalPalette.emerald.withValues(alpha: 0.18)
                          : (isDark
                              ? Colors.white.withValues(alpha: 0.06)
                              : const Color(0xFFF3F8F5)),
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: Icon(
                      _modeIcon(mode),
                      size: 20,
                      color: selected
                          ? _GoalPalette.emeraldPrimary
                          : textSecondary,
                    ),
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          mode.label,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            color: textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          mode.summary,
                          style: TextStyle(
                            fontSize: 11.5,
                            height: 1.3,
                            color: textSecondary,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          'Đạm ${mode.proteinPct}% · Carb ${mode.carbsPct}% · Béo ${mode.fatPct}%',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: selected
                                ? _GoalPalette.emeraldPrimary
                                : _GoalPalette.teal,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Icon(
                    selected
                        ? Icons.check_circle_rounded
                        : Icons.radio_button_unchecked_rounded,
                    color: selected
                        ? _GoalPalette.emerald
                        : textSecondary.withValues(alpha: 0.45),
                    size: 22,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
