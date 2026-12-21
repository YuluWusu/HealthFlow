// ignore_for_file: unnecessary_underscores

import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart'
    show FilteringTextInputFormatter, HapticFeedback;

import '../data/app_scope.dart';
import '../data/auth_scope.dart';
import '../data/nutrition_repository.dart';
import '../models/nutrition.dart';
import '../services/audio_service.dart';
import '../services/cross_module_intelligence.dart';
import '../theme/app_theme.dart';

/// Bảng màu nội bộ đồng bộ Design System Home v2.4.0 (Premium Emerald Glassmorphism).
class _WaterPalette {
  const _WaterPalette._();

  static const Color bgLight = Color(0xFFF1F7F4);
  static const Color surfaceLight = Color(0xFFFFFFFF);
  static const Color borderLight = Color(0xFFE2EFE9);
  static const Color mint = Color(0xFFEAF7F1);
  static const Color emerald = Color(0xFF10B981);
  static const Color emeraldPrimary = AppTheme.primary;
  static const Color teal = Color(0xFF0D9488);
  static const Color blue = Color(0xFF0EA5E9);
  static const Color blueDeep = Color(0xFF0284C7);
  static const Color blueTint = Color(0xFFE6F4FE);
  static const Color textPrimaryLight = Color(0xFF0F241D);
  static const Color textSecondaryLight = Color(0xFF5F736B);

  static Color bg(BuildContext context) =>
      AppTheme.isDark(context) ? AppTheme.darkBackground : bgLight;

  static Color surface(BuildContext context) =>
      AppTheme.isDark(context) ? AppTheme.darkSurface : surfaceLight;

  static Color elevated(BuildContext context) =>
      AppTheme.isDark(context) ? AppTheme.darkSurfaceElevated : const Color(0xFFF6FAF8);

  static Color border(BuildContext context) => AppTheme.isDark(context)
      ? Colors.white.withValues(alpha: 0.10)
      : borderLight;

  static Color textPrimary(BuildContext context) =>
      AppTheme.isDark(context) ? AppTheme.darkTextPrimary : textPrimaryLight;

  static Color textSecondary(BuildContext context) =>
      AppTheme.isDark(context) ? AppTheme.darkTextSecondary : textSecondaryLight;

  static Color blueSoft(BuildContext context) => AppTheme.isDark(context)
      ? blue.withValues(alpha: 0.16)
      : blueTint;

  static Color emeraldSoft(BuildContext context) => AppTheme.isDark(context)
      ? emerald.withValues(alpha: 0.16)
      : mint;

  static List<BoxShadow> cardShadow(BuildContext context,
      {double opacity = 0.05, double blur = 18}) {
    if (AppTheme.isDark(context)) {
      return [
        BoxShadow(
          color: Colors.black.withValues(alpha: 0.28),
          blurRadius: blur,
          offset: const Offset(0, 8),
        ),
      ];
    }
    return [
      BoxShadow(
        color: const Color(0xFF0F241D).withValues(alpha: opacity),
        blurRadius: blur,
        offset: const Offset(0, 8),
      ),
    ];
  }
}

/// 1250 -> "1,25", 2000 -> "2,0" (đơn vị lít).
String _fmtL(int ml) {
  final l = ml / 1000;
  final text = ml % 100 == 0 ? l.toStringAsFixed(1) : l.toStringAsFixed(2);
  return text.replaceAll('.', ',');
}

/// Màn hình riêng cho nước uống: xem tiến độ trong ngày và thêm nước theo
/// nhiều cách (250 ml, 500 ml, 1 lít, "1 cốc nước" tự đặt dung tích, hoặc
/// nhập số bất kỳ theo ml / lít).
class WaterScreen extends StatefulWidget {
  const WaterScreen({super.key});

  @override
  State<WaterScreen> createState() => _WaterScreenState();
}

class _WaterScreenState extends State<WaterScreen> {
  final TextEditingController _custom = TextEditingController();

  /// Đơn vị của ô nhập tay: false = ml, true = lít.
  bool _customInLiters = false;

  @override
  void dispose() {
    _hideToast();
    _custom.dispose();
    super.dispose();
  }

  /// Số ml đang gõ trong ô nhập tay (0 nếu trống/sai).
  int get _customMl {
    final text = _custom.text.trim().replaceAll(',', '.');
    final value = double.tryParse(text);
    if (value == null || value <= 0) return 0;
    final ml = _customInLiters ? value * 1000 : value;
    return ml.round().clamp(0, 5000).toInt();
  }

  Future<void> _add(NutritionRepository nutrition, int ml) async {
    if (ml <= 0) return;
    final user = AuthScope.of(context, listen: false).currentUser;
    if (user == null) return;
    HapticFeedback.selectionClick();
    AudioService().playWater();
    await nutrition.addWater(userId: user.id, deltaMl: ml);
    if (!mounted) return;
    _showToast(
      'Đã thêm $ml ml nước',
      actionLabel: 'Hoàn tác',
      onAction: () => nutrition.undoWater(userId: user.id),
    );
  }

  OverlayEntry? _toast;
  Timer? _toastTimer;

  void _hideToast() {
    _toastTimer?.cancel();
    _toast?.remove();
    _toast = null;
  }

  /// Thông báo nhỏ dạng pop-up, tự biến mất sau ~2 giây và không bám sang màn khác.
  void _showToast(String message, {String? actionLabel, VoidCallback? onAction}) {
    _hideToast();
    final entry = OverlayEntry(
      builder: (_) => _Toast(
        message: message,
        actionLabel: actionLabel,
        onAction: () {
          _hideToast();
          onAction?.call();
        },
      ),
    );
    _toast = entry;
    Overlay.of(context).insert(entry);
    _toastTimer = Timer(const Duration(milliseconds: 2200), _hideToast);
  }

  /// Bớt một lượng nước đã ghi nhầm.
  Future<void> _remove(NutritionRepository nutrition) async {
    final user = AuthScope.of(context, listen: false).currentUser;
    if (user == null) return;
    final ml = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _RemoveSheet(
        currentMl: nutrition.waterMl,
        canUndo: nutrition.canUndoWater,
      ),
    );
    if (ml == null || !mounted) return;
    if (ml < 0) {
      final undone = await nutrition.undoWater(userId: user.id);
      if (!mounted || undone == 0) return;
      _showToast(undone > 0
          ? 'Đã bỏ lần thêm $undone ml'
          : 'Đã khôi phục ${-undone} ml');
      return;
    }
    final amount = ml.clamp(0, nutrition.waterMl).toInt();
    if (amount <= 0) return;
    await nutrition.addWater(userId: user.id, deltaMl: -amount);
    if (mounted) {
      _showToast(
        'Đã bớt $amount ml nước',
        actionLabel: 'Hoàn tác',
        onAction: () => nutrition.undoWater(userId: user.id),
      );
    }
  }

  Future<void> _addCustom(NutritionRepository nutrition) async {
    final ml = _customMl;
    if (ml <= 0) return;
    FocusScope.of(context).unfocus();
    await _add(nutrition, ml);
    _custom.clear();
    if (mounted) setState(() {});
  }

  /// Xóa số đang gõ trong ô nhập tay (không đụng tới lượng nước đã ghi).
  void _clearCustom() {
    HapticFeedback.selectionClick();
    _custom.clear();
    setState(() {});
  }

  Future<void> _editGoal(NutritionRepository nutrition, int current) async {
    final user = AuthScope.of(context, listen: false).currentUser;
    if (user == null) return;
    final picked = await showDialog<int>(
      context: context,
      builder: (_) => _GoalDialog(
        initial: current,
        isCustom: NutritionRepository.customWaterGoalMl != null,
      ),
    );
    if (picked == null) return;
    // -1: quay về mục tiêu tự động theo cân nặng.
    await nutrition.setWaterGoal(
      userId: user.id,
      ml: picked < 0 ? null : picked,
    );
  }

  Future<void> _editCup(NutritionRepository nutrition) async {
    final user = AuthScope.of(context, listen: false).currentUser;
    if (user == null) return;
    final picked = await showDialog<int>(
      context: context,
      builder: (_) => _CupDialog(initial: nutrition.cupMl),
    );
    if (picked == null) return;
    await nutrition.setCupMl(userId: user.id, ml: picked);
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final nutrition = app.nutrition;
    final user = AuthScope.of(context, listen: false).currentUser;

    return LeaderThemeScope(
      child: Builder(
        builder: (context) {
          final isDark = AppTheme.isDark(context);
          return Scaffold(
            extendBodyBehindAppBar: true,
            backgroundColor: _WaterPalette.bg(context),
            appBar: AppBar(
              backgroundColor: Colors.transparent,
              elevation: 0,
              scrolledUnderElevation: 0,
              leadingWidth: 64,
              leading: Center(
                child: Padding(
                  padding: const EdgeInsets.only(left: 14),
                  child: _GlassIconButton(
                    icon: Icons.arrow_back_ios_new_rounded,
                    tooltip: 'Quay lại',
                    onTap: () => Navigator.of(context).maybePop(),
                  ),
                ),
              ),
              title: Text(
                'Nước uống',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 20,
                  letterSpacing: -0.3,
                  color: _WaterPalette.textPrimary(context),
                ),
              ),
            ),
            body: ListenableBuilder(
              listenable: Listenable.merge([nutrition, app.workout]),
              builder: (context, _) {
                final baseGoal =
                    NutritionRepository.waterGoalFor(user?.weightKg ?? 55);
                final extraWorkoutMl = nutrition.isToday
                    ? CrossModuleIntelligenceEngine.fromScope(
                        user: user,
                        appData: app,
                      ).postWorkoutAdvice.extraWaterMl
                    : 0;
                final goal = baseGoal + extraWorkoutMl;

                final fromDrinks = [
                  for (final e in nutrition.todayEntries)
                    if (e.waterMl > 0) e,
                ];

                final progress = goal <= 0
                    ? 0.0
                    : (nutrition.waterMl / goal).clamp(0.0, 1.0).toDouble();
                final topPad =
                    MediaQuery.of(context).padding.top + kToolbarHeight;

                return Stack(
                  children: [
                    Positioned.fill(
                      child: _WaterBackground(progress: progress),
                    ),
                    ListView(
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      padding: EdgeInsets.fromLTRB(18, topPad + 10, 18, 36),
                      children: [
                        _ProgressCard(
                          ml: nutrition.waterMl,
                          goal: goal,
                          baseGoal: baseGoal,
                          extraWorkoutMl: extraWorkoutMl,
                          onEditGoal: () => _editGoal(nutrition, baseGoal),
                        ),
                        const SizedBox(height: 22),
                        const _SectionLabel(
                          'Thêm nhanh',
                          icon: Icons.bolt_rounded,
                        ),
                        const SizedBox(height: 11),
                        Row(
                          children: [
                            Expanded(
                              child: _QuickButton(
                                label: '+250 ml',
                                subtitle: '1 ly nhỏ',
                                dropSize: 20,
                                onTap: () => _add(nutrition, 250),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: _QuickButton(
                                label: '+500 ml',
                                subtitle: '1 chai vừa',
                                dropSize: 25,
                                onTap: () => _add(nutrition, 500),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: _QuickButton(
                                label: '+1 lít',
                                subtitle: '1 bình lớn',
                                dropSize: 30,
                                onTap: () => _add(nutrition, 1000),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        _CupCard(
                          cupMl: nutrition.cupMl,
                          onDrink: () => _add(nutrition, nutrition.cupMl),
                          onEdit: () => _editCup(nutrition),
                        ),
                        const SizedBox(height: 22),
                        const _SectionLabel(
                          'Nhập số khác',
                          icon: Icons.tune_rounded,
                        ),
                        const SizedBox(height: 11),
                        _buildCustomCard(context, nutrition, isDark: isDark),
                        if (nutrition.waterMl > 0) ...[
                          const SizedBox(height: 12),
                          _AdjustWaterButton(
                            onTap: () {
                              AudioService().playSlide();
                              _remove(nutrition);
                            },
                          ),
                        ],
                        if (fromDrinks.isNotEmpty) ...[
                          const SizedBox(height: 22),
                          _SectionLabel(
                            'Từ đồ uống đã ghi',
                            icon: Icons.local_cafe_rounded,
                            trailing: '${fromDrinks.length} món',
                          ),
                          const SizedBox(height: 11),
                          _DrinkList(entries: fromDrinks),
                        ],
                      ],
                    ),
                  ],
                );
              },
            ),
          );
        },
      ),
    );
  }

  Widget _buildCustomCard(
    BuildContext context,
    NutritionRepository nutrition, {
    required bool isDark,
  }) {
    final ml = _customMl;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _WaterPalette.surface(context),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: _WaterPalette.border(context)),
        boxShadow: _WaterPalette.cardShadow(context, opacity: 0.045, blur: 16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _custom,
                  onChanged: (_) => setState(() {}),
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
                  ],
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: _WaterPalette.textPrimary(context),
                  ),
                  decoration: InputDecoration(
                    hintText: _customInLiters ? 'Ví dụ 1,5' : 'Ví dụ 350',
                    hintStyle: TextStyle(
                      fontWeight: FontWeight.w500,
                      color: _WaterPalette.textSecondary(context)
                          .withValues(alpha: 0.7),
                    ),
                    prefixIcon: const Icon(
                      Icons.water_drop_outlined,
                      size: 20,
                      color: _WaterPalette.blue,
                    ),
                    suffixText: _customInLiters ? 'lít' : 'ml',
                    suffixStyle: const TextStyle(
                      fontWeight: FontWeight.w700,
                      color: _WaterPalette.blue,
                    ),
                    suffixIcon: _custom.text.isEmpty
                        ? null
                        : IconButton(
                            onPressed: _clearCustom,
                            tooltip: 'Xóa số đã nhập',
                            icon: const Icon(Icons.cancel_rounded, size: 20),
                            color: _WaterPalette.textSecondary(context),
                          ),
                    isDense: true,
                    filled: true,
                    fillColor: _WaterPalette.elevated(context),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 14,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide(color: _WaterPalette.border(context)),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide(color: _WaterPalette.border(context)),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: const BorderSide(
                        color: _WaterPalette.blue,
                        width: 1.5,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: _WaterPalette.elevated(context),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: _WaterPalette.border(context)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _UnitChip(
                      label: 'ml',
                      selected: !_customInLiters,
                      onTap: () => setState(() => _customInLiters = false),
                    ),
                    _UnitChip(
                      label: 'lít',
                      selected: _customInLiters,
                      onTap: () => setState(() => _customInLiters = true),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (ml > 0) ...[
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.only(left: 4),
              child: Text(
                _customInLiters
                    ? 'Quy đổi: $ml ml nước'
                    : 'Quy đổi: ${_fmtL(ml)} L nước',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: isDark
                      ? const Color(0xFF7DD3FC)
                      : _WaterPalette.blueDeep,
                ),
              ),
            ),
          ],
          const SizedBox(height: 12),
          _GradientActionButton(
            enabled: ml > 0,
            label: ml > 0 ? 'Thêm $ml ml' : 'Nhập lượng nước',
            icon: ml > 0 ? Icons.add_circle_outline_rounded : null,
            onPressed: ml > 0 ? () => _addCustom(nutrition) : null,
          ),
        ],
      ),
    );
  }
}

class _GlassIconButton extends StatelessWidget {
  const _GlassIconButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = AppTheme.isDark(context);
    return Tooltip(
      message: tooltip,
      child: Material(
        color: isDark
            ? Colors.white.withValues(alpha: 0.09)
            : Colors.white.withValues(alpha: 0.80),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(
            color: isDark
                ? Colors.white.withValues(alpha: 0.14)
                : _WaterPalette.borderLight,
          ),
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: SizedBox(
            width: 40,
            height: 40,
            child: Icon(
              icon,
              size: 18,
              color: _WaterPalette.textPrimary(context),
            ),
          ),
        ),
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text, {this.icon, this.trailing});

  final String text;
  final IconData? icon;
  final String? trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        if (icon != null) ...[
          Container(
            width: 26,
            height: 26,
            decoration: BoxDecoration(
              color: _WaterPalette.blueSoft(context),
              borderRadius: BorderRadius.circular(9),
            ),
            child: Icon(icon, size: 15, color: _WaterPalette.blue),
          ),
          const SizedBox(width: 8),
        ],
        Text(
          text,
          style: TextStyle(
            fontSize: 15.5,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.2,
            color: _WaterPalette.textPrimary(context),
          ),
        ),
        if (trailing != null) ...[
          const Spacer(),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: _WaterPalette.blueSoft(context),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              trailing!,
              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: _WaterPalette.blue,
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// Thẻ tiến độ Hero Glassmorphism: quả cầu sóng nước 3D + lít đã uống/mục tiêu.
class _ProgressCard extends StatelessWidget {
  const _ProgressCard({
    required this.ml,
    required this.goal,
    int? baseGoal,
    this.extraWorkoutMl = 0,
    required this.onEditGoal,
  }) : baseGoal = baseGoal ?? goal;

  final int ml;
  final int goal;
  final int baseGoal;
  final int extraWorkoutMl;
  final VoidCallback onEditGoal;

  @override
  Widget build(BuildContext context) {
    final isDark = AppTheme.isDark(context);
    final disableAnim = MediaQuery.disableAnimationsOf(context);
    final progress = goal <= 0 ? 0.0 : (ml / goal).clamp(0.0, 1.0).toDouble();
    final done = goal > 0 && ml >= goal;
    final remain = (goal - ml).clamp(0, goal).toInt();

    final cardColor = isDark
        ? AppTheme.darkSurface.withValues(alpha: 0.86)
        : Colors.white.withValues(alpha: 0.88);
    final borderColor = isDark
        ? Colors.white.withValues(alpha: 0.12)
        : _WaterPalette.borderLight.withValues(alpha: 0.95);

    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: cardColor,
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: isDark
                  ? [
                      const Color(0xFF15262C).withValues(alpha: 0.92),
                      AppTheme.darkSurface.withValues(alpha: 0.88),
                    ]
                  : [
                      Colors.white.withValues(alpha: 0.94),
                      const Color(0xFFF0FAF8).withValues(alpha: 0.88),
                    ],
            ),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: borderColor, width: 1.2),
            boxShadow: _WaterPalette.cardShadow(
              context,
              opacity: 0.06,
              blur: 24,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  _LiquidWaveOrb(
                    progress: progress,
                    size: 102,
                    done: done,
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: done
                                    ? _WaterPalette.emeraldSoft(context)
                                    : _WaterPalette.blueSoft(context),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    done
                                        ? Icons.check_circle_rounded
                                        : Icons.water_drop_rounded,
                                    size: 12.5,
                                    color: done
                                        ? _WaterPalette.emerald
                                        : _WaterPalette.blue,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    done ? 'Hoàn thành' : 'Hôm nay',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: done
                                          ? _WaterPalette.emerald
                                          : _WaterPalette.blue,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const Spacer(),
                            Tooltip(
                              message: 'Đổi mục tiêu nước',
                              child: Material(
                                color: _WaterPalette.blueSoft(context),
                                borderRadius: BorderRadius.circular(12),
                                child: InkWell(
                                  onTap: onEditGoal,
                                  borderRadius: BorderRadius.circular(12),
                                  child: const SizedBox(
                                    width: 34,
                                    height: 34,
                                    child: Icon(
                                      Icons.edit_rounded,
                                      size: 17,
                                      color: _WaterPalette.blue,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          crossAxisAlignment: WrapCrossAlignment.end,
                          spacing: 6,
                          runSpacing: 2,
                          children: [
                            Text(
                              _fmtL(ml),
                              style: TextStyle(
                                fontSize: 34,
                                fontWeight: FontWeight.w900,
                                letterSpacing: -1.0,
                                height: 1,
                                color: done
                                    ? _WaterPalette.emerald
                                    : (isDark
                                        ? const Color(0xFF38BDF8)
                                        : _WaterPalette.blueDeep),
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.only(bottom: 4),
                              child: Text(
                                '/ ${_fmtL(goal)} L',
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                  color: _WaterPalette.textSecondary(context),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 5),
                        Text(
                          '$ml ml đã uống',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: _WaterPalette.textSecondary(context),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              // Thanh tiến độ gradient mượt mà.
              TweenAnimationBuilder<double>(
                tween: Tween<double>(end: progress),
                duration: disableAnim
                    ? Duration.zero
                    : const Duration(milliseconds: 650),
                curve: Curves.easeOutCubic,
                builder: (context, value, _) {
                  return Container(
                    height: 10,
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: isDark
                          ? Colors.white.withValues(alpha: 0.08)
                          : const Color(0xFFE1EFF6),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: FractionallySizedBox(
                        widthFactor: value.clamp(0.0, 1.0),
                        child: Container(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(20),
                            gradient: LinearGradient(
                              colors: done
                                  ? const [
                                      _WaterPalette.teal,
                                      _WaterPalette.emerald,
                                    ]
                                  : const [
                                      _WaterPalette.blue,
                                      _WaterPalette.teal,
                                    ],
                            ),
                            boxShadow: value > 0.02
                                ? [
                                    BoxShadow(
                                      color: (done
                                              ? _WaterPalette.emerald
                                              : _WaterPalette.blue)
                                          .withValues(alpha: 0.35),
                                      blurRadius: 8,
                                      offset: const Offset(0, 2),
                                    ),
                                  ]
                                : null,
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Icon(
                    done
                        ? Icons.verified_rounded
                        : Icons.trending_up_rounded,
                    size: 15,
                    color: done ? _WaterPalette.emerald : _WaterPalette.blue,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      done
                          ? 'Đã đạt mục tiêu nước hôm nay. Giữ nhịp này nhé!'
                          : 'Còn thiếu ${_fmtL(remain)} L để đạt mục tiêu.',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500,
                        color: done
                            ? (isDark
                                ? const Color(0xFF6EE7B7)
                                : _WaterPalette.emeraldPrimary)
                            : _WaterPalette.textSecondary(context),
                      ),
                    ),
                  ),
                ],
              ),
              if (extraWorkoutMl > 0) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: _WaterPalette.blueSoft(context),
                    borderRadius: BorderRadius.circular(13),
                    border: Border.all(
                      color: _WaterPalette.blue.withValues(
                        alpha: isDark ? 0.32 : 0.22,
                      ),
                    ),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.fitness_center_rounded,
                        size: 15,
                        color: _WaterPalette.blue,
                      ),
                      const SizedBox(width: 7),
                      Expanded(
                        child: Text(
                          'Mục tiêu nền ${_fmtL(baseGoal)} L (33 ml/kg) + bù vận động +$extraWorkoutMl ml',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: isDark
                                ? const Color(0xFF7DD3FC)
                                : _WaterPalette.blueDeep,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Quả cầu sóng nước 3D có viền tiến độ + sóng động bên trong + phản quang kính.
class _LiquidWaveOrb extends StatefulWidget {
  const _LiquidWaveOrb({
    required this.progress,
    this.size = 102,
    this.done = false,
  });

  final double progress;
  final double size;
  final bool done;

  @override
  State<_LiquidWaveOrb> createState() => _LiquidWaveOrbState();
}

class _LiquidWaveOrbState extends State<_LiquidWaveOrb>
    with SingleTickerProviderStateMixin {
  late final AnimationController _waveCtrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 3600),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final disableAnim = MediaQuery.disableAnimationsOf(context);
    if (disableAnim) {
      if (_waveCtrl.isAnimating) _waveCtrl.stop();
    } else if (!_waveCtrl.isAnimating) {
      _waveCtrl.repeat();
    }
  }

  @override
  void dispose() {
    _waveCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = AppTheme.isDark(context);
    final disableAnim = MediaQuery.disableAnimationsOf(context);
    final pct = (widget.progress * 100).round();

    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: RepaintBoundary(
        child: TweenAnimationBuilder<double>(
          tween: Tween<double>(end: widget.progress.clamp(0.0, 1.0)),
          duration: disableAnim
              ? Duration.zero
              : const Duration(milliseconds: 700),
          curve: Curves.easeOutCubic,
          builder: (_, level, __) {
            return Stack(
              alignment: Alignment.center,
              children: [
                CustomPaint(
                  size: Size.square(widget.size),
                  painter: _LiquidOrbPainter(
                    phase: _waveCtrl,
                    level: level,
                    isDark: isDark,
                    done: widget.done,
                  ),
                ),
                // Nhãn % nổi rõ ràng trên mọi mức nước (0% - 100%).
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: (level > 0.45
                            ? Colors.black.withValues(alpha: 0.18)
                            : (isDark
                                ? Colors.black.withValues(alpha: 0.30)
                                : Colors.white.withValues(alpha: 0.72))),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(
                    '$pct%',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                      letterSpacing: -0.5,
                      color: level > 0.45
                          ? Colors.white
                          : (isDark
                              ? Colors.white
                              : _WaterPalette.textPrimaryLight),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _LiquidOrbPainter extends CustomPainter {
  _LiquidOrbPainter({
    required this.phase,
    required this.level,
    required this.isDark,
    required this.done,
  }) : super(repaint: phase);

  final Animation<double> phase;
  final double level;
  final bool isDark;
  final bool done;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final outerRadius = size.width / 2 - 2;
    const ringWidth = 4.5;
    final innerRadius = outerRadius - ringWidth - 4;
    final v = phase.value;

    // Đổ bóng nhẹ phía dưới quả cầu.
    canvas.drawCircle(
      center + const Offset(0, 4),
      innerRadius,
      Paint()
        ..color = (done ? _WaterPalette.emerald : _WaterPalette.blue)
            .withValues(alpha: isDark ? 0.25 : 0.18)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
    );

    // Vòng track tiến độ ngoài.
    canvas.drawCircle(
      center,
      outerRadius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = ringWidth
        ..color = isDark
            ? Colors.white.withValues(alpha: 0.10)
            : const Color(0xFFD7EBE6),
    );

    // Cung tiến độ ngoài có gradient.
    if (level > 0.001) {
      final arcRect = Rect.fromCircle(center: center, radius: outerRadius);
      final sweep = 2 * math.pi * level.clamp(0.0, 1.0);
      canvas.drawArc(
        arcRect,
        -math.pi / 2,
        sweep,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = ringWidth
          ..strokeCap = StrokeCap.round
          ..shader = SweepGradient(
            startAngle: -math.pi / 2,
            endAngle: 1.5 * math.pi,
            colors: done
                ? const [_WaterPalette.teal, _WaterPalette.emerald]
                : const [
                    _WaterPalette.blue,
                    _WaterPalette.teal,
                    _WaterPalette.blue,
                  ],
          ).createShader(arcRect),
      );
    }

    final innerRect = Rect.fromCircle(center: center, radius: innerRadius);
    final sphereClip = Path()..addOval(innerRect);

    // Nền kính 3D bên trong quả cầu.
    canvas.save();
    canvas.clipPath(sphereClip);
    canvas.drawRect(
      innerRect,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.35, -0.45),
          radius: 1.2,
          colors: isDark
              ? const [Color(0xFF1F3642), Color(0xFF0E1D24)]
              : const [Color(0xFFFFFFFF), Color(0xFFE6F4FE)],
        ).createShader(innerRect),
    );

    // Mực nước: giữ tối thiểu 8% để thấy sóng đẹp mắt ngay cả khi chưa uống.
    final visualLevel = level <= 0 ? 0.08 : (0.10 + 0.84 * level);
    final waterTop = innerRect.bottom - innerRect.height * visualLevel;
    final tAngle = v * 2 * math.pi;

    // Lớp sóng sau (mờ hơn, màu teal/xanh sáng).
    _drawOrbWave(
      canvas,
      innerRect,
      baseY: waterTop - 2,
      amp: level >= 0.99 ? 2.5 : 5.0,
      phase: -tAngle + 1.4,
      color: (done ? _WaterPalette.emerald : _WaterPalette.teal)
          .withValues(alpha: 0.55),
    );

    // Lớp sóng trước (gradient 3D sâu).
    _drawOrbWaveGradient(
      canvas,
      innerRect,
      baseY: waterTop + 1,
      amp: level >= 0.99 ? 2.0 : 5.5,
      phase: tAngle,
      colors: done
          ? const [Color(0xFF34D399), _WaterPalette.emerald, Color(0xFF059669)]
          : const [Color(0xFF38BDF8), _WaterPalette.blue, _WaterPalette.teal],
    );

    // Bong bóng nhỏ li ti nổi lên bên trong nước.
    final bubbles = [
      (0.28, 3.0, 0.0),
      (0.55, 2.2, 0.42),
      (0.72, 2.8, 0.75),
    ];
    for (final (bx, br, offset) in bubbles) {
      final p = (v + offset) % 1.0;
      final cx = innerRect.left + innerRect.width * bx + math.sin(p * math.pi * 2) * 3;
      final cy = innerRect.bottom - p * (innerRect.bottom - waterTop);
      if (cy < waterTop + 2) continue;
      final alpha = (math.sin(p * math.pi) * 0.45).clamp(0.0, 0.45);
      canvas.drawCircle(
        Offset(cx, cy),
        br,
        Paint()..color = Colors.white.withValues(alpha: alpha),
      );
    }

    // Phản quang kính 3D ở góc trên trái & viền sáng đáy.
    canvas.drawOval(
      Rect.fromCenter(
        center: center + Offset(-innerRadius * 0.30, -innerRadius * 0.42),
        width: innerRadius * 0.72,
        height: innerRadius * 0.34,
      ),
      Paint()
        ..shader = RadialGradient(
          colors: [
            Colors.white.withValues(alpha: isDark ? 0.28 : 0.68),
            Colors.white.withValues(alpha: 0.0),
          ],
        ).createShader(innerRect),
    );
    canvas.restore();

    // Viền mảnh kính bao quanh quả cầu trong.
    canvas.drawCircle(
      center,
      innerRadius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = isDark
            ? Colors.white.withValues(alpha: 0.16)
            : Colors.white.withValues(alpha: 0.90),
    );
  }

  void _drawOrbWave(
    Canvas canvas,
    Rect bounds, {
    required double baseY,
    required double amp,
    required double phase,
    required Color color,
  }) {
    final path = Path()..moveTo(bounds.left, bounds.bottom);
    path.lineTo(bounds.left, baseY);
    for (double x = bounds.left; x <= bounds.right; x += 3) {
      final nx = (x - bounds.left) / bounds.width;
      final dy = math.sin(nx * 2 * math.pi * 1.15 + phase) * amp;
      path.lineTo(x, baseY + dy);
    }
    path.lineTo(bounds.right, bounds.bottom);
    path.close();
    canvas.drawPath(path, Paint()..color = color);
  }

  void _drawOrbWaveGradient(
    Canvas canvas,
    Rect bounds, {
    required double baseY,
    required double amp,
    required double phase,
    required List<Color> colors,
  }) {
    final path = Path()..moveTo(bounds.left, bounds.bottom);
    path.lineTo(bounds.left, baseY);
    for (double x = bounds.left; x <= bounds.right; x += 3) {
      final nx = (x - bounds.left) / bounds.width;
      final dy = math.sin(nx * 2 * math.pi * 1.0 + phase) * amp;
      path.lineTo(x, baseY + dy);
    }
    path.lineTo(bounds.right, bounds.bottom);
    path.close();
    canvas.drawPath(
      path,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: colors,
        ).createShader(bounds),
    );
  }

  @override
  bool shouldRepaint(_LiquidOrbPainter old) =>
      old.level != level || old.isDark != isDark || old.done != done;
}

/// Hiệu ứng nhún nhẹ khi bấm (finite animation).
class _PressScale extends StatefulWidget {
  const _PressScale({required this.child, this.onTap});

  final Widget child;
  final VoidCallback? onTap;

  @override
  State<_PressScale> createState() => _PressScaleState();
}

class _PressScaleState extends State<_PressScale> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final disableAnim = MediaQuery.disableAnimationsOf(context);
    return GestureDetector(
      onTapDown: widget.onTap == null ? null : (_) => setState(() => _down = true),
      onTapCancel: () => setState(() => _down = false),
      onTapUp: (_) => setState(() => _down = false),
      child: AnimatedScale(
        scale: (_down && !disableAnim) ? 0.96 : 1.0,
        duration: const Duration(milliseconds: 110),
        curve: Curves.easeOutCubic,
        child: widget.child,
      ),
    );
  }
}

/// Nút thêm nhanh dạng thẻ nổi tactile.
class _QuickButton extends StatelessWidget {
  const _QuickButton({
    required this.label,
    required this.subtitle,
    required this.dropSize,
    required this.onTap,
  });

  final String label;
  final String subtitle;
  final double dropSize;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = AppTheme.isDark(context);
    return _PressScale(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: _WaterPalette.surface(context),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: _WaterPalette.border(context)),
          boxShadow: _WaterPalette.cardShadow(context, opacity: 0.05, blur: 16),
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(22),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(22),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 15, horizontal: 8),
              child: Column(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: isDark
                            ? [
                                _WaterPalette.blue.withValues(alpha: 0.24),
                                _WaterPalette.teal.withValues(alpha: 0.16),
                              ]
                            : const [
                                Color(0xFFE6F4FE),
                                Color(0xFFEAF7F1),
                              ],
                      ),
                      borderRadius: BorderRadius.circular(15),
                    ),
                    child: Icon(
                      Icons.water_drop_rounded,
                      color: _WaterPalette.blue,
                      size: dropSize,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.2,
                      color: isDark
                          ? const Color(0xFF7DD3FC)
                          : _WaterPalette.blueDeep,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      color: _WaterPalette.textSecondary(context),
                    ),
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

/// "1 cốc nước": thẻ gradient Xanh-Ngọc mượt mà, bấm để thêm đúng dung tích, bút chì để đổi.
class _CupCard extends StatelessWidget {
  const _CupCard({
    required this.cupMl,
    required this.onDrink,
    required this.onEdit,
  });

  final int cupMl;
  final VoidCallback onDrink;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    return _PressScale(
      onTap: onDrink,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [_WaterPalette.blue, _WaterPalette.teal],
          ),
          boxShadow: [
            BoxShadow(
              color: _WaterPalette.blue.withValues(alpha: 0.28),
              blurRadius: 18,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(22),
          child: Stack(
            children: [
              // Điểm nhấn ánh sáng kính góc phải.
              Positioned(
                right: -18,
                top: -26,
                child: IgnorePointer(
                  child: Container(
                    width: 110,
                    height: 110,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white.withValues(alpha: 0.12),
                    ),
                  ),
                ),
              ),
              Material(
                color: Colors.transparent,
                child: Row(
                  children: [
                    Expanded(
                      child: InkWell(
                        onTap: onDrink,
                        borderRadius: const BorderRadius.horizontal(
                          left: Radius.circular(22),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(16, 15, 10, 15),
                          child: Row(
                            children: [
                              Container(
                                width: 46,
                                height: 46,
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.20),
                                  borderRadius: BorderRadius.circular(15),
                                  border: Border.all(
                                    color: Colors.white.withValues(alpha: 0.30),
                                  ),
                                ),
                                child: const Icon(
                                  Icons.local_drink_rounded,
                                  color: Colors.white,
                                  size: 24,
                                ),
                              ),
                              const SizedBox(width: 13),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'Uống 1 cốc nước',
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 15,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: -0.2,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      '1 cốc = $cupMl ml',
                                      style: TextStyle(
                                        color: Colors.white.withValues(alpha: 0.86),
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.20),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: const Text(
                                  '+1',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    Container(
                      width: 1,
                      height: 36,
                      color: Colors.white.withValues(alpha: 0.26),
                    ),
                    Tooltip(
                      message: 'Đổi dung tích cốc',
                      child: InkWell(
                        onTap: onEdit,
                        borderRadius: const BorderRadius.horizontal(
                          right: Radius.circular(22),
                        ),
                        child: const Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 22,
                          ),
                          child: Icon(
                            Icons.edit_rounded,
                            color: Colors.white,
                            size: 20,
                          ),
                        ),
                      ),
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
}

class _GradientActionButton extends StatelessWidget {
  const _GradientActionButton({
    required this.enabled,
    required this.label,
    required this.onPressed,
    this.icon,
  });

  final bool enabled;
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final isDark = AppTheme.isDark(context);
    return SizedBox(
      width: double.infinity,
      height: 48,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          gradient: enabled
              ? const LinearGradient(
                  colors: [_WaterPalette.blue, _WaterPalette.teal],
                )
              : null,
          color: enabled
              ? null
              : (isDark
                  ? Colors.white.withValues(alpha: 0.08)
                  : const Color(0xFFE5EFEC)),
          boxShadow: enabled
              ? [
                  BoxShadow(
                    color: _WaterPalette.blue.withValues(alpha: 0.24),
                    blurRadius: 12,
                    offset: const Offset(0, 5),
                  ),
                ]
              : null,
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            onTap: enabled ? onPressed : null,
            borderRadius: BorderRadius.circular(16),
            child: Center(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (icon != null) ...[
                    Icon(icon, size: 19, color: Colors.white),
                    const SizedBox(width: 7),
                  ],
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w800,
                      color: enabled
                          ? Colors.white
                          : _WaterPalette.textSecondary(context),
                    ),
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

class _UnitChip extends StatelessWidget {
  const _UnitChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
        decoration: BoxDecoration(
          color: selected ? _WaterPalette.blue : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: selected
                ? Colors.white
                : _WaterPalette.textSecondary(context),
          ),
        ),
      ),
    );
  }
}

class _AdjustWaterButton extends StatelessWidget {
  const _AdjustWaterButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: _WaterPalette.surface(context).withValues(alpha: 0.78),
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: _WaterPalette.border(context)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.edit_note_rounded,
                size: 20,
                color: _WaterPalette.textSecondary(context),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  'Uống nhầm? Chỉnh lại lượng nước',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: _WaterPalette.textSecondary(context),
                  ),
                ),
              ),
              const SizedBox(width: 4),
              Icon(
                Icons.chevron_right_rounded,
                size: 18,
                color: _WaterPalette.textSecondary(context),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Các đồ uống đã ghi trong bữa ăn của ngày và lượng nước chúng đã cộng vào.
class _DrinkList extends StatelessWidget {
  const _DrinkList({required this.entries});

  final List<MealEntry> entries;

  @override
  Widget build(BuildContext context) {
    final isDark = AppTheme.isDark(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      decoration: BoxDecoration(
        color: _WaterPalette.surface(context),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: _WaterPalette.border(context)),
        boxShadow: _WaterPalette.cardShadow(context, opacity: 0.045, blur: 16),
      ),
      child: Column(
        children: [
          for (int i = 0; i < entries.length; i++) ...[
            if (i > 0)
              Divider(
                height: 1,
                color: _WaterPalette.border(context),
              ),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 11),
              child: Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: _WaterPalette.blueSoft(context),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.local_cafe_rounded,
                      size: 18,
                      color: _WaterPalette.blue,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          entries[i].foodName,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: _WaterPalette.textPrimary(context),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          entries[i].slot.label,
                          style: TextStyle(
                            fontSize: 11.5,
                            color: _WaterPalette.textSecondary(context),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: _WaterPalette.blueSoft(context),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      '+${entries[i].waterMl} ml',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: isDark
                            ? const Color(0xFF7DD3FC)
                            : _WaterPalette.blueDeep,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Hộp thoại đặt mục tiêu nước mỗi ngày. Trả về ml, hoặc -1 = tự động.
class _GoalDialog extends StatefulWidget {
  const _GoalDialog({required this.initial, required this.isCustom});

  final int initial;
  final bool isCustom;

  @override
  State<_GoalDialog> createState() => _GoalDialogState();
}

class _GoalDialogState extends State<_GoalDialog> {
  static const _presets = [1500, 2000, 2500, 3000];

  late final TextEditingController _controller =
      TextEditingController(text: '${widget.initial}');

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  int get _value => int.tryParse(_controller.text.trim()) ?? 0;

  @override
  Widget build(BuildContext context) {
    final valid = _value >= 500 && _value <= 6000;

    return AlertDialog(
      backgroundColor: _WaterPalette.surface(context),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      title: Text(
        'Mục tiêu nước mỗi ngày',
        style: TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w800,
          color: _WaterPalette.textPrimary(context),
        ),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final ml in _presets)
                ChoiceChip(
                  label: Text('$ml ml'),
                  selected: _value == ml,
                  selectedColor: _WaterPalette.blueSoft(context),
                  side: BorderSide(
                    color: _value == ml
                        ? _WaterPalette.blue
                        : _WaterPalette.border(context),
                  ),
                  labelStyle: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: _value == ml
                        ? _WaterPalette.blueDeep
                        : _WaterPalette.textSecondary(context),
                  ),
                  onSelected: (_) => setState(() {
                    _controller.text = '$ml';
                  }),
                  showCheckmark: false,
                ),
            ],
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _controller,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              suffixText: 'ml',
              helperText: 'Từ 500 đến 6000 ml',
              isDense: true,
              filled: true,
              fillColor: _WaterPalette.elevated(context),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: _WaterPalette.border(context)),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: _WaterPalette.border(context)),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(
                  color: _WaterPalette.blue,
                  width: 1.5,
                ),
              ),
            ),
          ),
        ],
      ),
      actions: [
        if (widget.isCustom)
          TextButton(
            onPressed: () => Navigator.of(context).pop(-1),
            child: const Text('Tự động'),
          ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Hủy'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: _WaterPalette.blue,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          onPressed: valid ? () => Navigator.of(context).pop(_value) : null,
          child: const Text('Lưu'),
        ),
      ],
    );
  }
}

/// Hộp thoại đặt dung tích "1 cốc nước".
class _CupDialog extends StatefulWidget {
  const _CupDialog({required this.initial});

  final int initial;

  @override
  State<_CupDialog> createState() => _CupDialogState();
}

class _CupDialogState extends State<_CupDialog> {
  static const _presets = [200, 250, 330, 500, 750];

  late final TextEditingController _controller =
      TextEditingController(text: '${widget.initial}');

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  int get _value => int.tryParse(_controller.text.trim()) ?? 0;

  @override
  Widget build(BuildContext context) {
    final valid = _value >= 50 && _value <= 2000;

    return AlertDialog(
      backgroundColor: _WaterPalette.surface(context),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      title: Text(
        'Dung tích 1 cốc nước',
        style: TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w800,
          color: _WaterPalette.textPrimary(context),
        ),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final ml in _presets)
                ChoiceChip(
                  label: Text('$ml ml'),
                  selected: _value == ml,
                  selectedColor: _WaterPalette.blueSoft(context),
                  side: BorderSide(
                    color: _value == ml
                        ? _WaterPalette.blue
                        : _WaterPalette.border(context),
                  ),
                  labelStyle: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: _value == ml
                        ? _WaterPalette.blueDeep
                        : _WaterPalette.textSecondary(context),
                  ),
                  onSelected: (_) => setState(() {
                    _controller.text = '$ml';
                  }),
                  showCheckmark: false,
                ),
            ],
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _controller,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              suffixText: 'ml',
              helperText: 'Từ 50 đến 2000 ml',
              isDense: true,
              filled: true,
              fillColor: _WaterPalette.elevated(context),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: _WaterPalette.border(context)),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: _WaterPalette.border(context)),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(
                  color: _WaterPalette.blue,
                  width: 1.5,
                ),
              ),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Hủy'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: _WaterPalette.blue,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          onPressed: valid ? () => Navigator.of(context).pop(_value) : null,
          child: const Text('Lưu'),
        ),
      ],
    );
  }
}

/// Pop-up nhỏ ở đầu màn hình, tự trượt vào rồi mờ đi.
class _Toast extends StatelessWidget {
  const _Toast({required this.message, this.actionLabel, this.onAction});

  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.of(context).padding.top + 64;
    return Positioned(
      top: top,
      left: 24,
      right: 24,
      child: Material(
        color: Colors.transparent,
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: 1),
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          builder: (_, t, child) => Opacity(
            opacity: t,
            child: Transform.translate(
              offset: Offset(0, (1 - t) * -12),
              child: child,
            ),
          ),
          child: Center(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
              decoration: BoxDecoration(
                color: _WaterPalette.textPrimaryLight,
                borderRadius: BorderRadius.circular(30),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.14),
                ),
                boxShadow: AppTheme.softShadow(opacity: 0.22, blur: 18),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.water_drop_rounded,
                    color: _WaterPalette.blue,
                    size: 18,
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      message,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  if (actionLabel != null) ...[
                    const SizedBox(width: 12),
                    GestureDetector(
                      onTap: onAction,
                      child: const Text(
                        'Hoàn tác',
                        style: TextStyle(
                          color: Color(0xFF38BDF8),
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Bảng chọn lượng nước muốn bớt. Trả về số ml, hoặc -1 nếu chọn hoàn tác thao tác gần nhất.
class _RemoveSheet extends StatefulWidget {
  const _RemoveSheet({required this.currentMl, required this.canUndo});

  final int currentMl;
  final bool canUndo;

  @override
  State<_RemoveSheet> createState() => _RemoveSheetState();
}

class _RemoveSheetState extends State<_RemoveSheet> {
  final _c = TextEditingController();
  bool _liters = false;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  int get _ml {
    final v = double.tryParse(_c.text.trim().replaceAll(',', '.'));
    if (v == null || v <= 0) return 0;
    return (_liters ? v * 1000 : v).round().clamp(0, widget.currentMl).toInt();
  }

  @override
  Widget build(BuildContext context) {
    final ml = _ml;
    return Container(
      decoration: BoxDecoration(
        color: _WaterPalette.bg(context),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
      ),
      padding: EdgeInsets.fromLTRB(
        20,
        10,
        20,
        24 + MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: _WaterPalette.textSecondary(context)
                    .withValues(alpha: 0.25),
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Chỉnh lại lượng nước',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: _WaterPalette.textPrimary(context),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Hôm nay đã ghi ${widget.currentMl} ml. Nhập số muốn bớt đi nhé.',
            style: TextStyle(
              fontSize: 12.5,
              color: _WaterPalette.textSecondary(context),
            ),
          ),
          const SizedBox(height: 14),
          if (widget.canUndo)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () => Navigator.of(context).pop(-1),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: _WaterPalette.blueDeep,
                    backgroundColor: _WaterPalette.surface(context),
                    side: BorderSide(color: _WaterPalette.border(context)),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                  icon: const Icon(Icons.undo_rounded, size: 18),
                  label: const Text(
                    'Quay lại như trước',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: _WaterPalette.surface(context),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: _WaterPalette.border(context)),
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _c,
                        autofocus: true,
                        onChanged: (_) => setState(() {}),
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        inputFormatters: [
                          FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
                        ],
                        decoration: InputDecoration(
                          hintText: _liters ? 'Ví dụ 0,5' : 'Ví dụ 250',
                          suffixText: _liters ? 'lít' : 'ml',
                          isDense: true,
                          filled: true,
                          fillColor: _WaterPalette.elevated(context),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: BorderSide(
                              color: _WaterPalette.border(context),
                            ),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: BorderSide(
                              color: _WaterPalette.border(context),
                            ),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: const BorderSide(
                              color: _WaterPalette.blue,
                              width: 1.5,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: _WaterPalette.elevated(context),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: _WaterPalette.border(context),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _UnitChip(
                            label: 'ml',
                            selected: !_liters,
                            onTap: () => setState(() => _liters = false),
                          ),
                          _UnitChip(
                            label: 'lít',
                            selected: _liters,
                            onTap: () => setState(() => _liters = true),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                _GradientActionButton(
                  enabled: ml > 0,
                  label: ml > 0 ? 'Bớt $ml ml' : 'Nhập lượng muốn bớt',
                  onPressed:
                      ml > 0 ? () => Navigator.of(context).pop(ml) : null,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Nền nước: dải màu Xanh-Mint dịu mắt (#F1F7F4), sóng chuyển động và bong bóng nổi lên.
class _WaterBackground extends StatefulWidget {
  const _WaterBackground({required this.progress});

  final double progress;

  @override
  State<_WaterBackground> createState() => _WaterBackgroundState();
}

class _WaterBackgroundState extends State<_WaterBackground>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 14),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final disableAnim = MediaQuery.disableAnimationsOf(context);
    if (disableAnim) {
      if (_c.isAnimating) _c.stop();
    } else if (!_c.isAnimating) {
      _c.repeat();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = AppTheme.isDark(context);
    final disableAnim = MediaQuery.disableAnimationsOf(context);
    return IgnorePointer(
      child: RepaintBoundary(
        child: TweenAnimationBuilder<double>(
          tween: Tween(end: widget.progress),
          duration: disableAnim
              ? Duration.zero
              : const Duration(milliseconds: 700),
          curve: Curves.easeOutCubic,
          builder: (_, level, __) => CustomPaint(
            painter: _WavePainter(_c, level, isDark: isDark),
            size: Size.infinite,
          ),
        ),
      ),
    );
  }
}

class _WavePainter extends CustomPainter {
  _WavePainter(this.t, this.level, {required this.isDark}) : super(repaint: t);

  final Animation<double> t;
  final double level;
  final bool isDark;

  static const _bubbles = [
    [0.10, 7.0, 1.0, 0.00],
    [0.24, 4.5, 2.0, 0.35],
    [0.38, 9.0, 1.0, 0.62],
    [0.52, 5.0, 2.0, 0.10],
    [0.66, 8.0, 1.0, 0.80],
    [0.78, 4.0, 2.0, 0.55],
    [0.90, 6.5, 1.0, 0.28],
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final v = t.value;

    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: isDark
              ? const [
                  Color(0xFF0E1F28),
                  Color(0xFF0D181B),
                  AppTheme.darkBackground,
                ]
              : const [
                  Color(0xFFDFF2FC),
                  Color(0xFFEAF6F2),
                  _WaterPalette.bgLight,
                ],
          stops: const [0.0, 0.42, 1.0],
        ).createShader(Offset.zero & size),
    );

    final baseY = h * (1 - (0.11 + 0.27 * level));

    for (final b in _bubbles) {
      final p = (v * b[2] + b[3]) % 1.0;
      final y = h - p * (h - baseY + 12);
      final x = w * b[0] + math.sin((v * b[2] + b[3]) * 2 * math.pi * 2) * 10;
      final r = b[1];
      final fade = math.sin(p * math.pi).clamp(0.0, 1.0);
      canvas.drawCircle(
        Offset(x, y),
        r,
        Paint()..color = _WaterPalette.blue.withValues(alpha: 0.09 * fade),
      );
      canvas.drawCircle(
        Offset(x, y),
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.1
          ..color = _WaterPalette.blue.withValues(alpha: 0.22 * fade),
      );
    }

    _wave(
      canvas,
      size,
      baseY + 16,
      15,
      1,
      v * 2 * math.pi,
      _WaterPalette.teal.withValues(alpha: isDark ? 0.11 : 0.08),
    );
    _wave(
      canvas,
      size,
      baseY + 6,
      12,
      2,
      -v * 2 * math.pi + 1.2,
      _WaterPalette.blue.withValues(alpha: isDark ? 0.12 : 0.10),
    );
    _wave(
      canvas,
      size,
      baseY,
      9,
      1,
      v * 2 * math.pi * 2 + 2.4,
      _WaterPalette.blue.withValues(alpha: isDark ? 0.16 : 0.14),
    );
  }

  void _wave(
    Canvas canvas,
    Size size,
    double y,
    double amp,
    int cycles,
    double phase,
    Color color,
  ) {
    final path = Path()..moveTo(0, size.height);
    path.lineTo(0, y);
    for (double x = 0; x <= size.width; x += 4) {
      final dy = math.sin(x / size.width * 2 * math.pi * (cycles + 0.5) + phase);
      path.lineTo(x, y + dy * amp);
    }
    path.lineTo(size.width, size.height);
    path.close();
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_WavePainter old) =>
      old.level != level || old.isDark != isDark;
}
