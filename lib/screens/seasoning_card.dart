import 'package:flutter/material.dart';
import 'package:flutter/services.dart'
    show FilteringTextInputFormatter, HapticFeedback;

import '../data/auth_scope.dart';
import '../data/nutrition_repository.dart';
import '../models/ingredient.dart';
import '../models/nutrition.dart';
import '../theme/app_theme.dart';
import 'nutrition_cards.dart' show NutritionCard, suggestedSlot;

// Hệ màu đồng bộ Home v2.4.0 Premium Emerald Glassmorphism.
const Color _kBgMint = Color(0xFFF1F7F4);
const Color _kMintTint = Color(0xFFEAF7F1);
const Color _kCardBorder = Color(0xFFE2EFE9);
const Color _kEmerald = Color(0xFF10B981);
const Color _kTeal = Color(0xFF0D9488);
const Color _kTealTint = Color(0xFFE6F6F4);
const Color _kWarn = Color(0xFFF59E0B);
const Color _kWarnTint = Color(0xFFFEF3E2);
const Color _kWarnDeep = Color(0xFFB45309);
const Color _kOver = Color(0xFFEF4444);
const Color _kOverTint = Color(0xFFFEECEC);
const Color _kOverDeep = Color(0xFFB91C1C);
const Color _kTextPrimary = Color(0xFF0F241D);
const Color _kTextSecondary = Color(0xFF5F736B);

enum _SeasoningKind { salt, sugar, balanced }

_SeasoningKind _kindOf(Ingredient ing) {
  if (ing.sodium >= 2000) return _SeasoningKind.salt;
  if (ing.sugar >= 20) return _SeasoningKind.sugar;
  return _SeasoningKind.balanced;
}

Color _kindColor(_SeasoningKind kind) {
  switch (kind) {
    case _SeasoningKind.salt:
      return _kTeal;
    case _SeasoningKind.sugar:
      return _kWarn;
    case _SeasoningKind.balanced:
      return _kEmerald;
  }
}

Color _kindTint(_SeasoningKind kind) {
  switch (kind) {
    case _SeasoningKind.salt:
      return _kTealTint;
    case _SeasoningKind.sugar:
      return _kWarnTint;
    case _SeasoningKind.balanced:
      return _kMintTint;
  }
}

/// Thẻ "Nêm nếm thêm": ghi nhanh muối, đường, nước mắm, bột ngọt... mà bạn
/// nêm thêm lúc nấu/ăn, tính theo gram (1 muỗng cà phê ≈ 5 g, 1 muỗng canh
/// ≈ 15 g). Gia vị được lưu như một dòng nhật ký nên cộng vào đường/muối/natri
/// trong ngày.
class SeasoningCard extends StatelessWidget {
  const SeasoningCard({super.key, required this.nutrition});

  final NutritionRepository nutrition;

  @override
  Widget build(BuildContext context) {
    final items = [
      for (final i in nutrition.ingredients)
        if (i.isSeasoning) i,
    ];
    if (items.isEmpty) return const SizedBox.shrink();

    return NutritionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: _kMintTint,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: const Icon(
                  Icons.soup_kitchen_rounded,
                  size: 18,
                  color: _kEmerald,
                ),
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  'Nêm nếm thêm',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: _kTextPrimary,
                  ),
                ),
              ),
              const _LegendDot(
                color: _kTeal,
                backgroundColor: _kTealTint,
                label: 'Muối',
              ),
              const SizedBox(width: 6),
              const _LegendDot(
                color: _kWarn,
                backgroundColor: _kWarnTint,
                label: 'Đường',
              ),
            ],
          ),
          const SizedBox(height: 6),
          const Text(
            'Lỡ nêm thêm mắm, muối, đường, bột ngọt...? Chạm để ghi nhanh theo gram.',
            style: TextStyle(
              fontSize: 12,
              height: 1.35,
              color: _kTextSecondary,
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final ing in items)
                _SeasoningChip(
                  ingredient: ing,
                  onTap: () => _open(context, ing),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _open(BuildContext context, Ingredient ing) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _SeasoningSheet(nutrition: nutrition, ingredient: ing),
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({
    required this.color,
    required this.backgroundColor,
    required this.label,
  });

  final Color color;
  final Color backgroundColor;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: color == _kWarn ? _kWarnDeep : color,
            ),
          ),
        ],
      ),
    );
  }
}

class _SeasoningChip extends StatelessWidget {
  const _SeasoningChip({
    required this.ingredient,
    required this.onTap,
  });

  final Ingredient ingredient;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final kind = _kindOf(ingredient);
    final dotColor = _kindColor(kind);
    final chipBg = kind == _SeasoningKind.balanced ? _kBgMint : _kindTint(kind);

    return Material(
      color: chipBg,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.fromLTRB(10, 7, 8, 7),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: kind == _SeasoningKind.balanced
                  ? _kCardBorder
                  : dotColor.withValues(alpha: 0.24),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(
                  color: dotColor,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                ingredient.name,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: _kTextPrimary,
                ),
              ),
              const SizedBox(width: 4),
              Icon(
                Icons.add_rounded,
                size: 14,
                color: dotColor == _kWarn ? _kWarnDeep : dotColor,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SeasoningSheet extends StatefulWidget {
  const _SeasoningSheet({required this.nutrition, required this.ingredient});

  final NutritionRepository nutrition;
  final Ingredient ingredient;

  @override
  State<_SeasoningSheet> createState() => _SeasoningSheetState();
}

class _SeasoningSheetState extends State<_SeasoningSheet> {
  static const _quick = [1, 2, 5, 10, 15, 20];

  late final TextEditingController _controller =
      TextEditingController(text: '5');
  late MealSlot _slot = suggestedSlot(widget.nutrition);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  int get _grams => int.tryParse(_controller.text.trim()) ?? 0;

  void _setGrams(int g) {
    final clamped = g.clamp(1, 500);
    setState(() {
      _controller.text = '$clamped';
      _controller.selection = TextSelection.collapsed(
        offset: _controller.text.length,
      );
    });
  }

  String _n(double v) {
    final s = v.toStringAsFixed(1);
    return (s.endsWith('.0') ? s.substring(0, s.length - 2) : s)
        .replaceAll('.', ',');
  }

  Future<void> _add() async {
    final user = AuthScope.of(context, listen: false).currentUser;
    if (user == null || _grams <= 0) return;
    final n = widget.nutrition;
    final goal = n.summary.calorieGoal;
    final messenger = ScaffoldMessenger.of(context);
    final name = widget.ingredient.name;
    final slotLabel = _slot.label.toLowerCase();
    final grams = _grams;
    HapticFeedback.selectionClick();
    Navigator.of(context).pop();
    final entry = await n.addFood(
      userId: user.id,
      food: widget.ingredient.toFoodItem(),
      slot: _slot,
      portion: grams / 100,
      calorieGoal: goal,
    );
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          persist: false,
          duration: const Duration(seconds: 5),
          behavior: SnackBarBehavior.floating,
          backgroundColor: _kTextPrimary,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          content: Text(
            'Đã thêm $grams g $name vào $slotLabel.',
            style: const TextStyle(color: Colors.white),
          ),
          action: SnackBarAction(
            label: 'Hoàn tác',
            textColor: const Color(0xFF6EE7B7),
            onPressed: () => n.removeEntry(
              userId: user.id,
              entryId: entry.id,
              calorieGoal: goal,
            ),
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final ing = widget.ingredient;
    final g = _grams;
    final valid = g > 0 && g <= 500;
    final kind = _kindOf(ing);
    final accent = _kindColor(kind);
    final accentTint = _kindTint(kind);

    final saltG = valid ? saltGramsOf(ing.sodiumFor(g)) : 0.0;
    final sugarG = valid ? ing.sugarFor(g) : 0.0;
    final kcal = valid ? ing.caloriesFor(g) : 0;

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Container(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: _kCardBorder,
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: accentTint,
                        borderRadius: BorderRadius.circular(13),
                        border: Border.all(
                          color: accent.withValues(alpha: 0.25),
                        ),
                      ),
                      child: Icon(
                        kind == _SeasoningKind.sugar
                            ? Icons.icecream_rounded
                            : (kind == _SeasoningKind.salt
                                ? Icons.grain_rounded
                                : Icons.soup_kitchen_rounded),
                        size: 20,
                        color: accent,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            ing.name,
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: _kTextPrimary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          const Text(
                            '1 muỗng cà phê ≈ 5 g · 1 muỗng canh ≈ 15 g',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: _kTextSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final q in _quick)
                      ChoiceChip(
                        label: Text('$q g'),
                        selected: g == q,
                        showCheckmark: false,
                        selectedColor: _kEmerald,
                        backgroundColor: _kBgMint,
                        side: BorderSide(
                          color: g == q ? _kEmerald : _kCardBorder,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                        labelStyle: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: g == q ? Colors.white : _kTextPrimary,
                        ),
                        onSelected: (_) => _setGrams(q),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    _StepButton(
                      icon: Icons.remove_rounded,
                      onTap: g > 1 ? () => _setGrams(g - 1) : null,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: _controller,
                        textAlign: TextAlign.center,
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                        ],
                        onChanged: (_) => setState(() {}),
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: _kTextPrimary,
                        ),
                        decoration: InputDecoration(
                          suffixText: 'g',
                          helperText: 'Từ 1 đến 500 g',
                          isDense: true,
                          filled: true,
                          fillColor: _kBgMint,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: const BorderSide(color: _kCardBorder),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: const BorderSide(color: _kCardBorder),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: const BorderSide(
                              color: _kEmerald,
                              width: 1.5,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    _StepButton(
                      icon: Icons.add_rounded,
                      onTap: g < 500 ? () => _setGrams(g + 1) : null,
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 6,
                  runSpacing: 8,
                  children: [
                    for (final s in MealSlot.values)
                      ChoiceChip(
                        label: Text(s.label),
                        selected: _slot == s,
                        showCheckmark: false,
                        selectedColor: _kMintTint,
                        backgroundColor: _kBgMint,
                        side: BorderSide(
                          color: _slot == s ? _kEmerald : _kCardBorder,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                        labelStyle: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: _slot == s ? AppTheme.primary : _kTextPrimary,
                        ),
                        onSelected: (_) => setState(() => _slot = s),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: valid ? _kMintTint : _kOverTint,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: valid
                          ? _kEmerald.withValues(alpha: 0.25)
                          : _kOver.withValues(alpha: 0.3),
                    ),
                  ),
                  child: valid
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '$g g ≈ $kcal kcal · đường ${_n(sugarG)} g · muối ${_n(saltG)} g',
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: _kTextPrimary,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 6,
                              children: [
                                _NutrientPill(
                                  label: 'Calo',
                                  value: '$kcal kcal',
                                  color: AppTheme.primary,
                                  backgroundColor: Colors.white,
                                ),
                                _NutrientPill(
                                  label: 'Đường',
                                  value: '${_n(sugarG)} g',
                                  color: sugarG >= 10 ? _kOverDeep : _kWarnDeep,
                                  backgroundColor:
                                      sugarG >= 10 ? _kOverTint : _kWarnTint,
                                ),
                                _NutrientPill(
                                  label: 'Muối',
                                  value: '${_n(saltG)} g',
                                  color: saltG >= 2 ? _kOverDeep : _kTeal,
                                  backgroundColor:
                                      saltG >= 2 ? _kOverTint : _kTealTint,
                                ),
                              ],
                            ),
                          ],
                        )
                      : const Text(
                          'Nhập số gram hợp lệ (1–500 g).',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: _kOverDeep,
                          ),
                        ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: FilledButton.icon(
                    onPressed: valid ? _add : null,
                    style: FilledButton.styleFrom(
                      backgroundColor: AppTheme.primary,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    icon: const Icon(Icons.add_circle_outline_rounded, size: 19),
                    label: const Text(
                      'Thêm vào nhật ký',
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                      ),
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

class _StepButton extends StatelessWidget {
  const _StepButton({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Material(
        color: onTap != null ? _kMintTint : _kBgMint,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Container(
            width: 42,
            height: 44,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: _kCardBorder),
            ),
            child: Icon(
              icon,
              size: 20,
              color: onTap != null ? AppTheme.primary : _kTextSecondary,
            ),
          ),
        ),
      ),
    );
  }
}

class _NutrientPill extends StatelessWidget {
  const _NutrientPill({
    required this.label,
    required this.value,
    required this.color,
    required this.backgroundColor,
  });

  final String label;
  final String value;
  final Color color;
  final Color backgroundColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.22)),
      ),
      child: Text(
        '$label: $value',
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }
}
