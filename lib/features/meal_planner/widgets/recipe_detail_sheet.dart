import 'package:flutter/material.dart';

import '../../../theme/app_theme.dart';
import '../models/generated_meal_plan.dart';
import '../models/meal_planner_constants.dart';
import '../models/meal_planner_profile.dart';
import '../models/smart_recipe.dart';

/// Mở modal bottom sheet chi tiết công thức, định lượng theo khẩu phần và các bước nấu.
Future<void> showSmartRecipeDetailSheet(
  BuildContext context, {
  required PlannedMealSlot slot,
  required MealPlannerProfile profile,
  required VoidCallback onLogToday,
  VoidCallback? onSwap,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (sheetContext) => RecipeDetailSheet(
      slot: slot,
      profile: profile,
      onLogToday: () {
        Navigator.of(sheetContext).pop();
        onLogToday();
      },
      onSwap: onSwap == null
          ? null
          : () {
              Navigator.of(sheetContext).pop();
              onSwap();
            },
    ),
  );
}

/// Nội dung bottom sheet chi tiết một món ăn trong thực đơn thông minh.
class RecipeDetailSheet extends StatelessWidget {
  const RecipeDetailSheet({
    super.key,
    required this.slot,
    required this.profile,
    required this.onLogToday,
    this.onSwap,
  });

  final PlannedMealSlot slot;
  final MealPlannerProfile profile;
  final VoidCallback onLogToday;
  final VoidCallback? onSwap;

  static String _formatNumber(double value) {
    if ((value - value.roundToDouble()).abs() < 0.05) {
      return value.round().toString();
    }
    return value.toStringAsFixed(1);
  }

  static String _formatIngredientAmount(double amount, String unit) {
    final amountText = _formatNumber(amount);
    return unit.trim().isEmpty ? amountText : '$amountText ${unit.trim()}';
  }

  static String _difficultyLabel(String difficulty) {
    switch (difficulty) {
      case 'easy':
        return 'Dễ làm';
      case 'medium':
        return 'Trung bình';
      case 'hard':
        return 'Công phu';
      default:
        return difficulty;
    }
  }

  static Color _difficultyAccent(String difficulty) {
    switch (difficulty) {
      case 'easy':
        return AppTheme.primary;
      case 'medium':
        return AppTheme.orange;
      case 'hard':
        return AppTheme.danger;
      default:
        return AppTheme.blue;
    }
  }

  @override
  Widget build(BuildContext context) {
    final recipe = slot.recipe;
    final surface = AppTheme.surfaceOf(context);
    final elevated = AppTheme.elevatedSurfaceOf(context);
    final textPrimary = AppTheme.textPrimaryOf(context);
    final textSecondary = AppTheme.textSecondaryOf(context);
    final borderColor = AppTheme.borderColorOf(context);

    final servingMultiplier = profile.servingMultiplier;
    final grossCost = recipe.grossCostForProfile(profile);
    final netCost = recipe.netShoppingCostForProfile(profile);
    final savedCost = (grossCost - netCost).clamp(0, grossCost);
    final pantrySet = profile.pantryIngredients.toSet();
    final appliances = recipe.requiredAppliances.isEmpty
        ? const ['no_cook']
        : recipe.requiredAppliances;

    return DraggableScrollableSheet(
      initialChildSize: 0.85,
      minChildSize: 0.52,
      maxChildSize: 0.95,
      expand: false,
      builder: (context, scrollController) {
        return Container(
          decoration: BoxDecoration(
            color: surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
          ),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 10, bottom: 6),
                child: Container(
                  width: 42,
                  height: 4.5,
                  decoration: BoxDecoration(
                    color: borderColor,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              Expanded(
                child: ListView(
                  controller: scrollController,
                  padding: const EdgeInsets.fromLTRB(20, 6, 20, 20),
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        _BadgePill(
                          label: slot.mealSlot.label,
                          background: AppTheme.tintOf(
                            context,
                            AppTheme.lightGreen,
                            AppTheme.primary,
                          ),
                          foreground: AppTheme.primary,
                          icon: Icons.restaurant_rounded,
                        ),
                        _BadgePill(
                          label: _difficultyLabel(recipe.difficulty),
                          background: AppTheme.tintOf(
                            context,
                            AppTheme.lightBlue,
                            _difficultyAccent(recipe.difficulty),
                          ),
                          foreground: _difficultyAccent(recipe.difficulty),
                        ),
                        _BadgePill(
                          label: '${recipe.totalMinutes} phút',
                          background: AppTheme.tintOf(
                            context,
                            AppTheme.lightOrange,
                            AppTheme.orange,
                          ),
                          foreground: AppTheme.orange,
                          icon: Icons.schedule_rounded,
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      recipe.name,
                      style: TextStyle(
                        fontFamily: AppTheme.fontFamily,
                        fontSize: 21,
                        fontWeight: FontWeight.w800,
                        height: 1.25,
                        color: textPrimary,
                      ),
                    ),
                    if (recipe.description.trim().isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        recipe.description,
                        style: TextStyle(
                          fontSize: 13.5,
                          height: 1.45,
                          color: textSecondary,
                        ),
                      ),
                    ],
                    const SizedBox(height: 8),
                    Text(
                      'Chuẩn bị ${recipe.prepMinutes} phút · Nấu ${recipe.cookMinutes} phút',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: textSecondary,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        for (final id in appliances)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: elevated,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: borderColor),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.kitchen_rounded,
                                  size: 14,
                                  color: textSecondary,
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  applianceLabel(id),
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: textPrimary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Dinh dưỡng mỗi khẩu phần người lớn',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: textPrimary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _NutritionPill(
                          label: 'Calo',
                          value: '${recipe.caloriesPerServing} kcal',
                          accent: AppTheme.primary,
                          lightTint: AppTheme.lightGreen,
                        ),
                        _NutritionPill(
                          label: 'Đạm',
                          value: '${_formatNumber(recipe.protein)} g',
                          accent: AppTheme.blue,
                          lightTint: AppTheme.lightBlue,
                        ),
                        _NutritionPill(
                          label: 'Carb',
                          value: '${_formatNumber(recipe.carbs)} g',
                          accent: AppTheme.orange,
                          lightTint: AppTheme.lightOrange,
                        ),
                        _NutritionPill(
                          label: 'Béo',
                          value: '${_formatNumber(recipe.fat)} g',
                          accent: AppTheme.pink,
                          lightTint: AppTheme.lightPink,
                        ),
                        _NutritionPill(
                          label: 'Chất xơ',
                          value: '${_formatNumber(recipe.fiber)} g',
                          accent: AppTheme.purple,
                          lightTint: AppTheme.lightPurple,
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppTheme.tintOf(
                          context,
                          AppTheme.lightGreen,
                          AppTheme.primary,
                        ),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: AppTheme.primary.withValues(alpha: 0.25),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(
                                Icons.payments_rounded,
                                size: 18,
                                color: AppTheme.primary,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'Chi phí ước tính cho khẩu phần '
                                  '${_formatNumber(servingMultiplier)}x',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: textPrimary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      savedCost > 0
                                          ? 'Cần mua thêm'
                                          : 'Tổng chi phí món',
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        color: textSecondary,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      formatVnd(netCost),
                                      style: const TextStyle(
                                        fontSize: 17,
                                        fontWeight: FontWeight.w800,
                                        color: AppTheme.primary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(
                                    'Tổng giá trị nguyên liệu',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      color: textSecondary,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    formatVnd(grossCost),
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                      color: textPrimary,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                          if (savedCost > 0) ...[
                            const SizedBox(height: 6),
                            Text(
                              'Đã trừ ${formatVnd(savedCost)} nhờ nguyên liệu có sẵn trong bếp.',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: AppTheme.primary,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Nguyên liệu (${recipe.ingredients.length})',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: textPrimary,
                            ),
                          ),
                        ),
                        Text(
                          'Nhân ${_formatNumber(servingMultiplier)}x khẩu phần',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: textSecondary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    if (recipe.ingredients.isEmpty)
                      Text(
                        'Chưa có danh sách nguyên liệu chi tiết cho món này.',
                        style: TextStyle(fontSize: 13, color: textSecondary),
                      )
                    else
                      Container(
                        decoration: BoxDecoration(
                          color: elevated,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: borderColor),
                        ),
                        child: Column(
                          children: [
                            for (var i = 0; i < recipe.ingredients.length; i++)
                              _IngredientRow(
                                ingredient: recipe.ingredients[i],
                                profile: profile,
                                inPantry: pantrySet.contains(
                                  recipe.ingredients[i].tag,
                                ),
                                formattedAmount: _formatIngredientAmount(
                                  recipe.ingredients[i].scaledAmount(
                                    servingMultiplier,
                                  ),
                                  recipe.ingredients[i].unit,
                                ),
                                showDivider: i < recipe.ingredients.length - 1,
                              ),
                          ],
                        ),
                      ),
                    const SizedBox(height: 18),
                    Text(
                      'Cách làm (${recipe.steps.length} bước)',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: textPrimary,
                      ),
                    ),
                    const SizedBox(height: 10),
                    for (var i = 0; i < recipe.steps.length; i++)
                      Padding(
                        padding: EdgeInsets.only(
                          bottom: i == recipe.steps.length - 1 ? 0 : 12,
                        ),
                        child: Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: elevated,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: borderColor),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 9,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color: AppTheme.tintOf(
                                    context,
                                    AppTheme.lightGreen,
                                    AppTheme.primary,
                                  ),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  'Bước ${i + 1}',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w800,
                                    color: AppTheme.primary,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  recipe.steps[i],
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    height: 1.48,
                                    color: textPrimary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                decoration: BoxDecoration(
                  color: surface,
                  border: Border(top: BorderSide(color: borderColor)),
                ),
                child: SafeArea(
                  top: false,
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final narrow = constraints.maxWidth < 360;
                      final swapBtn = onSwap == null
                          ? null
                          : OutlinedButton.icon(
                              onPressed: onSwap,
                              style: OutlinedButton.styleFrom(
                                foregroundColor: AppTheme.primary,
                                side: BorderSide(
                                  color: AppTheme.primary.withValues(
                                    alpha: 0.5,
                                  ),
                                ),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 12,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                              icon: const Icon(
                                Icons.swap_horiz_rounded,
                                size: 18,
                              ),
                              label: const Text(
                                'Đổi món khác',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            );

                      final logBtn = FilledButton.icon(
                        onPressed: onLogToday,
                        style: FilledButton.styleFrom(
                          backgroundColor: AppTheme.primary,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        icon: const Icon(
                          Icons.add_task_rounded,
                          size: 18,
                        ),
                        label: const Text(
                          'Ghi vào nhật ký hôm nay',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      );

                      if (swapBtn == null) {
                        return SizedBox(width: double.infinity, child: logBtn);
                      }
                      if (narrow) {
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            logBtn,
                            const SizedBox(height: 8),
                            swapBtn,
                          ],
                        );
                      }
                      return Row(
                        children: [
                          Expanded(flex: 2, child: swapBtn),
                          const SizedBox(width: 10),
                          Expanded(flex: 3, child: logBtn),
                        ],
                      );
                    },
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _BadgePill extends StatelessWidget {
  const _BadgePill({
    required this.label,
    required this.background,
    required this.foreground,
    this.icon,
  });

  final String label;
  final Color background;
  final Color foreground;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: foreground),
            const SizedBox(width: 5),
          ],
          Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: foreground,
            ),
          ),
        ],
      ),
    );
  }
}

class _NutritionPill extends StatelessWidget {
  const _NutritionPill({
    required this.label,
    required this.value,
    required this.accent,
    required this.lightTint,
  });

  final String label;
  final String value;
  final Color accent;
  final Color lightTint;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
      decoration: BoxDecoration(
        color: AppTheme.tintOf(context, lightTint, accent),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
              color: AppTheme.textSecondaryOf(context),
            ),
          ),
          const SizedBox(height: 1),
          Text(
            value,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w800,
              color: accent,
            ),
          ),
        ],
      ),
    );
  }
}

class _IngredientRow extends StatelessWidget {
  const _IngredientRow({
    required this.ingredient,
    required this.profile,
    required this.inPantry,
    required this.formattedAmount,
    required this.showDivider,
  });

  final RecipeIngredient ingredient;
  final MealPlannerProfile profile;
  final bool inPantry;
  final String formattedAmount;
  final bool showDivider;

  @override
  Widget build(BuildContext context) {
    final textPrimary = AppTheme.textPrimaryOf(context);
    final textSecondary = AppTheme.textSecondaryOf(context);
    final borderColor = AppTheme.borderColorOf(context);
    final scaledCost = ingredient.scaledCostVnd(
      servingMultiplier: profile.servingMultiplier,
      priceMultiplier: profile.priceMultiplier,
    );

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Icon(
                inPantry
                    ? Icons.check_circle_rounded
                    : Icons.shopping_bag_outlined,
                size: 18,
                color: inPantry ? AppTheme.primary : textSecondary,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      ingredient.name,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: textPrimary,
                      ),
                    ),
                    if (inPantry) ...[
                      const SizedBox(height: 4),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: AppTheme.tintOf(
                            context,
                            AppTheme.lightGreen,
                            AppTheme.primary,
                          ),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Text(
                          'Có sẵn trong bếp',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.primary,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    formattedAmount,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    inPantry ? '0đ' : formatVnd(scaledCost),
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: inPantry ? AppTheme.primary : textSecondary,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        if (showDivider) Divider(height: 1, color: borderColor),
      ],
    );
  }
}
