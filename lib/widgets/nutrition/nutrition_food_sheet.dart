import 'dart:io' show File;
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart'
    show FilteringTextInputFormatter, HapticFeedback;

import '../../data/auth_scope.dart';
import '../../data/nutrition_repository.dart';
import '../../data/vietnam_food_source.dart';
import '../../models/nutrition.dart';
import '../../screens/add_food_screen.dart';
import '../../screens/meal_photo_screen.dart';
import '../../screens/recipe_builder_screen.dart';
import '../../services/meal_photo_library.dart';
import '../../theme/food_images.dart';
import 'nutrition_design_system.dart';

/// Mở bottom sheet chi tiết món ăn với giao diện Emerald Glassmorphism.
Future<void> showNutritionFoodSheet(
  BuildContext context, {
  required FoodItem food,
  required MealSlot initialSlot,
  required NutritionRepository nutrition,
  String? photoPath,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => NutritionFoodSheet(
      food: food,
      initialSlot: initialSlot,
      nutrition: nutrition,
      photoPath: photoPath,
    ),
  );
}

/// Bottom sheet chọn cách thêm món ăn: danh mục có sẵn, nhận diện ảnh AI, hoặc tự nấu.
Future<void> chooseNutritionAddFood(
  BuildContext context,
  NutritionRepository nutrition, {
  MealSlot? defaultSlot,
}) async {
  final slot = defaultSlot ?? mealSlotForNow();
  final pick = await showModalBottomSheet<_NutritionAddMode>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (ctx) => _ChooseAddFoodSheet(defaultSlot: slot),
  );
  if (pick == null || !context.mounted) return;

  switch (pick) {
    case _NutritionAddMode.catalog:
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => AddFoodScreen(initialSlot: slot),
        ),
      );
    case _NutritionAddMode.photo:
      final auth = AuthScope.of(context, listen: false);
      final user = auth.currentUser;
      if (user == null) return;
      final picked = await Navigator.of(context).push<PhotoChoice>(
        MaterialPageRoute<PhotoChoice>(
          builder: (_) => MealPhotoScreen(
            nutrition: nutrition,
            userId: user.id,
          ),
        ),
      );
      if (!context.mounted ||
          picked == null ||
          auth.currentUser?.id != user.id) {
        return;
      }
      await showNutritionFoodSheet(
        context,
        food: picked.food,
        initialSlot: slot,
        nutrition: nutrition,
        photoPath: picked.path,
      );
    case _NutritionAddMode.recipe:
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => RecipeBuilderScreen(nutrition: nutrition),
        ),
      );
  }
}

enum _NutritionAddMode { catalog, photo, recipe }

class _ChooseAddFoodSheet extends StatelessWidget {
  const _ChooseAddFoodSheet({required this.defaultSlot});

  final MealSlot defaultSlot;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: NutritionPalette.background,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 42,
                  height: 4,
                  decoration: BoxDecoration(
                    color: NutritionPalette.textSecondary.withValues(alpha: 0.25),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Thêm món ăn',
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                        color: NutritionPalette.textPrimary,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: nutritionSlotTint(defaultSlot),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          nutritionSlotIcon(defaultSlot),
                          size: 14,
                          color: nutritionSlotColor(defaultSlot),
                        ),
                        const SizedBox(width: 5),
                        Text(
                          defaultSlot.label,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: nutritionSlotColor(defaultSlot),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              const Text(
                'Chọn cách ghi nhận nhanh phù hợp với bữa ăn của bạn.',
                style: TextStyle(
                  fontSize: 12.5,
                  color: NutritionPalette.textSecondary,
                ),
              ),
              const SizedBox(height: 16),
              _AddOptionTile(
                icon: Icons.restaurant_menu_rounded,
                iconColor: NutritionPalette.emeraldDeep,
                iconBg: NutritionPalette.mintSurface,
                title: 'Chọn món có sẵn',
                subtitle: 'Tìm trong thực đơn Việt Nam, USDA hoặc tạo món mới',
                onTap: () => Navigator.pop(context, _NutritionAddMode.catalog),
              ),
              const SizedBox(height: 10),
              _AddOptionTile(
                icon: Icons.camera_alt_rounded,
                iconColor: Colors.white,
                iconBg: NutritionPalette.emerald,
                title: 'Nhận diện món ăn từ ảnh',
                subtitle: 'Chụp hoặc chọn ảnh để AI gợi ý món và calo nhanh',
                highlight: true,
                badge: 'AI Camera',
                onTap: () => Navigator.pop(context, _NutritionAddMode.photo),
              ),
              const SizedBox(height: 10),
              _AddOptionTile(
                icon: Icons.soup_kitchen_rounded,
                iconColor: NutritionPalette.calorieAccent,
                iconBg: NutritionPalette.calorieTint,
                title: 'Tự nấu từ nguyên liệu (tính gram)',
                subtitle: 'Ghép nguyên liệu thành công thức và tự tính dinh dưỡng',
                onTap: () => Navigator.pop(context, _NutritionAddMode.recipe),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AddOptionTile extends StatelessWidget {
  const _AddOptionTile({
    required this.icon,
    required this.iconColor,
    required this.iconBg,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.highlight = false,
    this.badge,
  });

  final IconData icon;
  final Color iconColor;
  final Color iconBg;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final bool highlight;
  final String? badge;

  @override
  Widget build(BuildContext context) {
    return NutritionPressScale(
      borderRadius: BorderRadius.circular(20),
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: highlight ? NutritionPalette.mintSurface : NutritionPalette.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: highlight
                ? NutritionPalette.emerald.withValues(alpha: 0.45)
                : NutritionPalette.cardBorder,
            width: highlight ? 1.4 : 1,
          ),
          boxShadow: NutritionPalette.cardShadow,
        ),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                gradient: highlight ? NutritionPalette.emeraldButtonGradient : null,
                color: highlight ? null : iconBg,
                borderRadius: BorderRadius.circular(15),
              ),
              child: Icon(icon, color: iconColor, size: 24),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          title,
                          style: const TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w800,
                            color: NutritionPalette.textPrimary,
                          ),
                        ),
                      ),
                      if (badge != null) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: NutritionPalette.emeraldDeep,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            badge!,
                            style: const TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontSize: 12,
                      color: NutritionPalette.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            Icon(
              Icons.chevron_right_rounded,
              color: highlight
                  ? NutritionPalette.emeraldDeep
                  : NutritionPalette.textSecondary,
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// NutritionFoodSheet
// ---------------------------------------------------------------------------

class NutritionFoodSheet extends StatefulWidget {
  const NutritionFoodSheet({
    super.key,
    required this.food,
    required this.initialSlot,
    required this.nutrition,
    this.photoPath,
  });

  final FoodItem food;
  final MealSlot initialSlot;
  final NutritionRepository nutrition;
  final String? photoPath;

  @override
  State<NutritionFoodSheet> createState() => _NutritionFoodSheetState();
}

class _NutritionFoodSheetState extends State<NutritionFoodSheet> {
  static const _portions = [0.5, 1.0, 1.5, 2.0];

  late MealSlot _slot = widget.initialSlot;
  double _portion = 1;
  bool _saving = false;
  bool _attachPhoto = true;

  /// Calo do người dùng tự nhập (null = tính theo khẩu phần).
  int? _customKcal;

  /// Ngày ăn. Mặc định là ngày đang xem; chọn ngày khác để lên lịch trước.
  late DateTime _day = widget.nutrition.selectedDay;

  FoodItem get food => widget.food;

  static DateTime _dayOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  bool get _isTodaySel => _dayOnly(_day) == _dayOnly(DateTime.now());
  bool get _isTomorrowSel =>
      _dayOnly(_day) == _dayOnly(DateTime.now().add(const Duration(days: 1)));

  Future<void> _pickDay() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _day,
      firstDate: DateTime(now.year - 2, 1, 1),
      lastDate: DateTime(now.year + 1, 12, 31),
      helpText: 'Chọn ngày ăn',
      cancelText: 'Hủy',
      confirmText: 'Chọn',
    );
    if (picked != null && mounted) setState(() => _day = _dayOnly(picked));
  }

  Future<void> _editKcal(int baseKcal) async {
    final v = await showDialog<int>(
      context: context,
      builder: (_) => _NutritionKcalDialog(initial: _customKcal ?? baseKcal),
    );
    if (v == null || !mounted) return;
    setState(() => _customKcal = v == baseKcal ? null : v);
  }

  String _portionLabel(double p) {
    final grams =
        food is CatalogFood ? (food as CatalogFood).servingGrams : null;
    if (isUsdaFood(food) && grams != null) return '${(grams * p).round()}g';
    switch (p) {
      case 0.5:
        return '½ phần';
      case 1.5:
        return '1½ phần';
      default:
        return '${p.toStringAsFixed(0)} phần';
    }
  }

  @override
  Widget build(BuildContext context) {
    final extra = food is CatalogFood ? food as CatalogFood : null;
    final baseKcal = (food.calories * _portion).round();
    final kcal = _customKcal ?? baseKcal;
    final k = (_customKcal != null && food.calories * _portion > 0)
        ? _customKcal! / (food.calories * _portion)
        : 1.0;

    final proteinG = food.protein * _portion * k;
    final carbsG = food.carbs * _portion * k;
    final fatG = food.fat * _portion * k;
    final totalMacroKcal = proteinG * 4 + carbsG * 4 + fatG * 9;
    final pPct = totalMacroKcal > 0 ? (proteinG * 4) / totalMacroKcal : 0.0;
    final cPct = totalMacroKcal > 0 ? (carbsG * 4) / totalMacroKcal : 0.0;
    final fPct = totalMacroKcal > 0 ? (fatG * 9) / totalMacroKcal : 0.0;

    final disableAnim = MediaQuery.disableAnimationsOf(context);

    return DraggableScrollableSheet(
      initialChildSize: 0.82,
      minChildSize: 0.52,
      maxChildSize: 0.95,
      expand: false,
      builder: (context, scroll) {
        return Container(
          decoration: const BoxDecoration(
            color: NutritionPalette.background,
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: Column(
            children: [
              const SizedBox(height: 10),
              Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                  color: NutritionPalette.textSecondary.withValues(alpha: 0.25),
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              Expanded(
                child: ListView(
                  controller: scroll,
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
                  children: [
                    // Hero Image with frosted glass favorite button
                    Stack(
                      children: [
                        Container(
                          height: 200,
                          width: double.infinity,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(24),
                            boxShadow: NutritionPalette.cardShadow,
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(24),
                            child: widget.photoPath != null
                                ? Image.file(
                                    File(widget.photoPath!),
                                    height: 200,
                                    width: double.infinity,
                                    fit: BoxFit.cover,
                                    cacheWidth: 900,
                                    errorBuilder: (_, _, _) => Container(
                                      color: nutritionFoodTint(food),
                                      alignment: Alignment.center,
                                      child: Icon(
                                        Icons.broken_image_outlined,
                                        color: nutritionFoodColor(food),
                                        size: 48,
                                      ),
                                    ),
                                  )
                                : FoodThumb(
                                    food: food,
                                    size: 200,
                                    width: double.infinity,
                                    radius: 24,
                                    cacheWidth: 900,
                                    background: nutritionFoodTint(food),
                                    fallback: Icon(
                                      nutritionFoodIcon(food),
                                      color: nutritionFoodColor(food),
                                      size: 64,
                                    ),
                                  ),
                          ),
                        ),
                        // Frosted glass favorite heart button
                        Positioned(
                          top: 12,
                          right: 12,
                          child: ListenableBuilder(
                            listenable: widget.nutrition,
                            builder: (context, _) {
                              final fav = widget.nutrition.isFavorite(food.id);
                              return ClipOval(
                                child: BackdropFilter(
                                  filter:
                                      ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                                  child: Material(
                                    color: Colors.white.withValues(alpha: 0.78),
                                    child: InkWell(
                                      onTap: () {
                                        HapticFeedback.selectionClick();
                                        widget.nutrition.toggleFavorite(food);
                                      },
                                      child: Tooltip(
                                        message: fav
                                            ? 'Bỏ yêu thích'
                                            : 'Yêu thích',
                                        child: Padding(
                                          padding: const EdgeInsets.all(10),
                                          child: Icon(
                                            fav
                                                ? Icons.favorite_rounded
                                                : Icons.favorite_border_rounded,
                                            size: 22,
                                            color: fav
                                                ? NutritionPalette.overLimit
                                                : NutritionPalette.textPrimary,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                        if (widget.photoPath != null)
                          Positioned(
                            bottom: 12,
                            left: 12,
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: BackdropFilter(
                                filter:
                                    ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 5,
                                  ),
                                  color: NutritionPalette.textPrimary
                                      .withValues(alpha: 0.65),
                                  child: const Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.auto_awesome_rounded,
                                        size: 13,
                                        color: Colors.white,
                                      ),
                                      SizedBox(width: 4),
                                      Text(
                                        'Ảnh nhận diện',
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                    if (widget.photoPath != null) ...[
                      const SizedBox(height: 12),
                      NutritionWhiteCard(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 4,
                        ),
                        radius: 18,
                        child: SwitchListTile.adaptive(
                          contentPadding: EdgeInsets.zero,
                          activeTrackColor: NutritionPalette.emerald,
                          title: const Text(
                            'Lưu ảnh trong nhật ký',
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: NutritionPalette.textPrimary,
                            ),
                          ),
                          subtitle: const Text(
                            'Đính kèm ảnh này vào dòng bữa ăn',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: NutritionPalette.textSecondary,
                            ),
                          ),
                          value: _attachPhoto,
                          onChanged: _saving
                              ? null
                              : (v) => setState(() => _attachPhoto = v),
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    // Title & Badges
                    Text(
                      food.name,
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: NutritionPalette.textPrimary,
                        letterSpacing: -0.3,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        if (extra != null && extra.source == FoodSource.vietnam)
                          _SheetBadge(
                            label: extra.vegetarian ? 'Món chay' : 'Món mặn',
                            icon: extra.vegetarian
                                ? Icons.eco_rounded
                                : Icons.restaurant_rounded,
                            color: extra.vegetarian
                                ? NutritionPalette.emeraldDeep
                                : NutritionPalette.calorieAccent,
                            background: extra.vegetarian
                                ? NutritionPalette.proteinTint
                                : NutritionPalette.calorieTint,
                          ),
                        if (extra != null && extra.group.isNotEmpty)
                          _SheetBadge(
                            label: extra.group,
                            color: NutritionPalette.textSecondary,
                            background: NutritionPalette.mintSurface,
                          ),
                        if (isUsdaFood(food))
                          const _SheetBadge(
                            label: 'USDA · 100g',
                            icon: Icons.public_rounded,
                            color: NutritionPalette.carb,
                            background: NutritionPalette.carbTint,
                          ),
                        if (food.servingLabel.isNotEmpty)
                          _SheetBadge(
                            label: food.servingLabel,
                            icon: Icons.scale_rounded,
                            color: NutritionPalette.textSecondary,
                            background: NutritionPalette.surface,
                            border: true,
                          ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    // Highlighted Calorie + 3 Macro Circular Rings + Micros Card
                    NutritionWhiteCard(
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 12,
                            ),
                            decoration: BoxDecoration(
                              color: NutritionPalette.mintSurface,
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(
                                color: NutritionPalette.cardBorder,
                              ),
                            ),
                            child: Column(
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    const Icon(
                                      Icons.local_fire_department_rounded,
                                      size: 24,
                                      color: NutritionPalette.calorieAccent,
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      '$kcal',
                                      style: const TextStyle(
                                        fontSize: 38,
                                        height: 1,
                                        fontWeight: FontWeight.w800,
                                        color: NutritionPalette.textPrimary,
                                      ),
                                    ),
                                    const Padding(
                                      padding: EdgeInsets.only(
                                        left: 6,
                                        bottom: 5,
                                      ),
                                      child: Text(
                                        'kcal',
                                        style: TextStyle(
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w700,
                                          color: NutritionPalette.textSecondary,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Material(
                                      color: NutritionPalette.surface,
                                      shape: const CircleBorder(),
                                      child: InkWell(
                                        customBorder: const CircleBorder(),
                                        onTap: () => _editKcal(baseKcal),
                                        child: const Tooltip(
                                          message: 'Chỉnh calo',
                                          child: Padding(
                                            padding: EdgeInsets.all(8),
                                            child: Icon(
                                              Icons.edit_rounded,
                                              size: 18,
                                              color:
                                                  NutritionPalette.emeraldDeep,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                if (_customKcal != null) ...[
                                  const SizedBox(height: 6),
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Text(
                                        'Đã chỉnh tay · gốc $baseKcal kcal',
                                        style: const TextStyle(
                                          fontSize: 11.5,
                                          color: NutritionPalette.textSecondary,
                                        ),
                                      ),
                                      const SizedBox(width: 4),
                                      TextButton(
                                        onPressed: () =>
                                            setState(() => _customKcal = null),
                                        style: TextButton.styleFrom(
                                          foregroundColor:
                                              NutritionPalette.emeraldDeep,
                                          visualDensity: VisualDensity.compact,
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                          ),
                                          textStyle: const TextStyle(
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                        child: const Text('Đặt lại'),
                                      ),
                                    ],
                                  ),
                                ],
                              ],
                            ),
                          ),
                          const SizedBox(height: 18),
                          // 3 NutritionCircularRing indicators for P / C / F
                          Row(
                            children: [
                              Expanded(
                                child: _MacroRingTile(
                                  label: 'Protein',
                                  grams: proteinG,
                                  percent: pPct,
                                  color: NutritionPalette.protein,
                                  tint: NutritionPalette.proteinTint,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: _MacroRingTile(
                                  label: 'Carb',
                                  grams: carbsG,
                                  percent: cPct,
                                  color: NutritionPalette.carb,
                                  tint: NutritionPalette.carbTint,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: _MacroRingTile(
                                  label: 'Fat',
                                  grams: fatG,
                                  percent: fPct,
                                  color: NutritionPalette.fat,
                                  tint: NutritionPalette.fatTint,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          const Divider(
                            height: 1,
                            color: NutritionPalette.divider,
                          ),
                          const SizedBox(height: 12),
                          // Micronutrients
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceAround,
                            children: [
                              _MicroItem(
                                label: 'Đường',
                                value: _microText(
                                  food.sugar * _portion * k,
                                  unknown: extra?.source == FoodSource.usda,
                                ),
                              ),
                              _MicroItem(
                                label: 'Muối',
                                value: _microText(
                                  saltGramsOf(food.sodium * _portion * k),
                                  unknown: extra?.source == FoodSource.usda &&
                                      food.sodium <= 0,
                                ),
                              ),
                              _MicroItem(
                                label: 'Chất xơ',
                                value: _microText(
                                  food.fiber * _portion * k,
                                  unknown: extra != null &&
                                      !extra.hasFiberData &&
                                      food.fiber <= 0,
                                ),
                              ),
                            ],
                          ),
                          if (extra != null &&
                              (extra.calcium != null ||
                                  extra.iron != null)) ...[
                            const SizedBox(height: 12),
                            Wrap(
                              alignment: WrapAlignment.spaceAround,
                              runAlignment: WrapAlignment.center,
                              spacing: 22,
                              runSpacing: 10,
                              children: [
                                if (extra.calcium != null)
                                  _MicroItem(
                                    label: 'Canxi',
                                    value:
                                        '${(extra.calcium! * _portion * k).round()} mg',
                                  ),
                                if (extra.iron != null)
                                  _MicroItem(
                                    label: 'Sắt',
                                    value:
                                        '${formatGrams(extra.iron! * _portion * k)} mg',
                                  ),
                              ],
                            ),
                          ],
                          const SizedBox(height: 10),
                          const Text(
                            'Đường, muối (quy đổi từ natri) và chất xơ là số ước tính.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 10.5,
                              color: NutritionPalette.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                    // Portion selector
                    const Text(
                      'Khẩu phần',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: NutritionPalette.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        for (final p in _portions) ...[
                          Expanded(
                            child: GestureDetector(
                              onTap: () {
                                HapticFeedback.selectionClick();
                                setState(() {
                                  _portion = p;
                                  _customKcal = null;
                                });
                              },
                              child: AnimatedContainer(
                                duration: disableAnim
                                    ? Duration.zero
                                    : const Duration(milliseconds: 180),
                                padding:
                                    const EdgeInsets.symmetric(vertical: 11),
                                decoration: BoxDecoration(
                                  color: _portion == p
                                      ? NutritionPalette.emeraldDeep
                                      : NutritionPalette.surface,
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: _portion == p
                                        ? NutritionPalette.emeraldDeep
                                        : NutritionPalette.cardBorder,
                                  ),
                                ),
                                child: Center(
                                  child: Text(
                                    _portionLabel(p),
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                      color: _portion == p
                                          ? Colors.white
                                          : NutritionPalette.textSecondary,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          if (p != _portions.last) const SizedBox(width: 8),
                        ],
                      ],
                    ),
                    const SizedBox(height: 18),
                    // MealSlot selector
                    const Text(
                      'Thêm vào bữa',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: NutritionPalette.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 10),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          for (final slot in MealSlot.values) ...[
                            _SheetPill(
                              label: slot.label,
                              icon: nutritionSlotIcon(slot),
                              selected: _slot == slot,
                              color: nutritionSlotColor(slot),
                              onTap: () {
                                HapticFeedback.selectionClick();
                                setState(() => _slot = slot);
                              },
                            ),
                            if (slot != MealSlot.values.last)
                              const SizedBox(width: 8),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                    // Date scheduler
                    const Text(
                      'Ngày ăn',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: NutritionPalette.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 3),
                    const Text(
                      'Mặc định là ngày đang xem. Chọn ngày khác nếu muốn lên lịch trước.',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: NutritionPalette.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 10),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          _SheetPill(
                            label: 'Hôm nay',
                            icon: Icons.today_rounded,
                            selected: _isTodaySel,
                            color: NutritionPalette.emeraldDeep,
                            onTap: () => setState(
                              () => _day = _dayOnly(DateTime.now()),
                            ),
                          ),
                          const SizedBox(width: 8),
                          _SheetPill(
                            label: 'Ngày mai',
                            icon: Icons.event_rounded,
                            selected: _isTomorrowSel,
                            color: NutritionPalette.emeraldDeep,
                            onTap: () => setState(
                              () => _day = _dayOnly(
                                DateTime.now().add(const Duration(days: 1)),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          _SheetPill(
                            label: (_isTodaySel || _isTomorrowSel)
                                ? 'Chọn ngày…'
                                : formatNutritionDay(_day),
                            icon: Icons.calendar_month_rounded,
                            selected: !_isTodaySel && !_isTomorrowSel,
                            color: NutritionPalette.emeraldDeep,
                            onTap: _pickDay,
                          ),
                        ],
                      ),
                    ),
                    // Main ingredients
                    if (extra != null && extra.ingredients.isNotEmpty) ...[
                      const SizedBox(height: 20),
                      const Text(
                        'Thành phần chính',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: NutritionPalette.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final item in extra.ingredients)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 11,
                                vertical: 7,
                              ),
                              decoration: BoxDecoration(
                                color: NutritionPalette.surface,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: NutritionPalette.cardBorder,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.eco_outlined,
                                    size: 13,
                                    color: NutritionPalette.emerald,
                                  ),
                                  const SizedBox(width: 5),
                                  Text(
                                    item,
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                      color: NutritionPalette.textPrimary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ],
                    if (isUsdaFood(food)) ...[
                      const SizedBox(height: 14),
                      const Text(
                        'Nguồn: USDA FoodData Central. Giá trị tham khảo cho thực phẩm chưa chế biến thêm.',
                        style: TextStyle(
                          fontSize: 11,
                          color: NutritionPalette.textSecondary,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              // Prominent Emerald CTA button
              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 14),
                  child: SizedBox(
                    width: double.infinity,
                    height: 54,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: _saving
                            ? null
                            : NutritionPalette.emeraldButtonGradient,
                        color: _saving
                            ? NutritionPalette.emerald.withValues(alpha: 0.5)
                            : null,
                        borderRadius: BorderRadius.circular(18),
                        boxShadow: _saving
                            ? null
                            : [
                                BoxShadow(
                                  color: NutritionPalette.emeraldDeep
                                      .withValues(alpha: 0.28),
                                  blurRadius: 16,
                                  offset: const Offset(0, 6),
                                ),
                              ],
                      ),
                      child: ElevatedButton.icon(
                        onPressed: _saving ? null : _submit,
                        icon: _saving
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.add_rounded, size: 22),
                        label: Text(
                          '${_isTodaySel ? 'Thêm vào' : 'Lên lịch'} ${_slot.label.toLowerCase()} · $kcal kcal',
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.transparent,
                          disabledBackgroundColor: Colors.transparent,
                          shadowColor: Colors.transparent,
                          foregroundColor: Colors.white,
                          disabledForegroundColor: Colors.white70,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(18),
                          ),
                          textStyle: const TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _submit() async {
    final auth = AuthScope.of(context, listen: false);
    final user = auth.currentUser;
    if (user == null) return;

    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _saving = true);

    final now = DateTime.now();
    final day = _dayOnly(_day);
    final isToday = day == _dayOnly(now);
    String? stored;
    if (widget.photoPath != null && _attachPhoto) {
      try {
        stored = await MealPhotoLibrary.persist(widget.photoPath!);
      } catch (_) {
        if (!mounted) return;
        setState(() => _saving = false);
        messenger.showSnackBar(
          const SnackBar(
            content: Text(
              'Không lưu được ảnh. Bạn có thể tắt lưu ảnh và thử lại.',
            ),
          ),
        );
        return;
      }
      if (!mounted || auth.currentUser?.id != user.id) {
        await MealPhotoLibrary.discard(stored);
        return;
      }
    }
    try {
      await widget.nutrition.addFood(
        photoPath: stored,
        userId: user.id,
        food: food,
        slot: _slot,
        calorieGoal: user.dailyCalorieGoal,
        portion: _portion,
        customCalories: _customKcal,
        eatenAt: DateTime(day.year, day.month, day.day, now.hour, now.minute),
      );
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      messenger.showSnackBar(
        const SnackBar(
          content: Text(
            'Không thể hoàn tất. Hãy kiểm tra nhật ký trước khi thử lại.',
          ),
        ),
      );
      return;
    }
    if (!mounted) return;
    navigator.pop();
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          persist: false,
          duration: const Duration(seconds: 5),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          content: Text(
            isToday
                ? 'Đã thêm ${food.name} (${_portionLabel(_portion)}) vào ${_slot.label.toLowerCase()}.'
                : 'Đã lên lịch ${food.name} vào ${_slot.label.toLowerCase()} · ${formatNutritionDay(day)}.',
          ),
          action: isToday
              ? null
              : SnackBarAction(
                  label: 'Xem ngày',
                  onPressed: () => widget.nutrition.selectDay(day),
                ),
        ),
      );
  }
}

class _SheetBadge extends StatelessWidget {
  const _SheetBadge({
    required this.label,
    required this.color,
    required this.background,
    this.icon,
    this.border = false,
  });

  final String label;
  final Color color;
  final Color background;
  final IconData? icon;
  final bool border;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(10),
        border: border ? Border.all(color: NutritionPalette.cardBorder) : null,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12.5, color: color),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class _MacroRingTile extends StatelessWidget {
  const _MacroRingTile({
    required this.label,
    required this.grams,
    required this.percent,
    required this.color,
    required this.tint,
  });

  final String label;
  final double grams;
  final double percent;
  final Color color;
  final Color tint;

  @override
  Widget build(BuildContext context) {
    final pctInt = (percent * 100).round();
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
      decoration: BoxDecoration(
        color: tint,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        children: [
          NutritionCircularRing(
            progress: percent,
            size: 56,
            strokeWidth: 6.5,
            color: color,
            trackColor: color.withValues(alpha: 0.18),
            duration: const Duration(milliseconds: 520),
            center: Text(
              '$pctInt%',
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '${formatGrams(grams)} g',
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: NutritionPalette.textPrimary,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: NutritionPalette.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

String _microText(double value, {bool unknown = false}) =>
    unknown && value <= 0 ? '—' : '${formatGrams(value)} g';

class _MicroItem extends StatelessWidget {
  const _MicroItem({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          value,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w800,
            color: NutritionPalette.textPrimary,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: NutritionPalette.textSecondary,
          ),
        ),
      ],
    );
  }
}

class _SheetPill extends StatelessWidget {
  const _SheetPill({
    required this.label,
    required this.icon,
    required this.selected,
    required this.color,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final disableAnim = MediaQuery.disableAnimationsOf(context);
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: disableAnim
            ? Duration.zero
            : const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(
          color: selected ? color : NutritionPalette.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? color : NutritionPalette.cardBorder,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 16,
              color: selected ? Colors.white : color,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: selected ? Colors.white : NutritionPalette.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Hộp thoại chỉnh calo. Tự quản lý [TextEditingController].
class _NutritionKcalDialog extends StatefulWidget {
  const _NutritionKcalDialog({required this.initial});

  final int initial;

  @override
  State<_NutritionKcalDialog> createState() => _NutritionKcalDialogState();
}

class _NutritionKcalDialogState extends State<_NutritionKcalDialog> {
  late final TextEditingController _c =
      TextEditingController(text: '${widget.initial}');
  String? _error;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _save() {
    final v = int.tryParse(_c.text.trim());
    if (v == null || v < 0 || v > 5000) {
      setState(() => _error = 'Nhập số từ 0 đến 5000.');
      return;
    }
    Navigator.of(context).pop(v);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: NutritionPalette.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      title: const Text(
        'Chỉnh calo',
        style: TextStyle(
          color: NutritionPalette.textPrimary,
          fontWeight: FontWeight.w800,
        ),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: _c,
            autofocus: true,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            onSubmitted: (_) => _save(),
            decoration: InputDecoration(
              suffixText: 'kcal',
              errorText: _error,
              filled: true,
              fillColor: NutritionPalette.background,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide:
                    const BorderSide(color: NutritionPalette.cardBorder),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(
                  color: NutritionPalette.emeraldDeep,
                  width: 1.5,
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          const Text(
            'Protein, carb và fat sẽ tự điều chỉnh theo cùng tỉ lệ.',
            style: TextStyle(
              fontSize: 11.5,
              color: NutritionPalette.textSecondary,
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          style: TextButton.styleFrom(
            foregroundColor: NutritionPalette.textSecondary,
          ),
          child: const Text('Hủy'),
        ),
        FilledButton(
          onPressed: _save,
          style: FilledButton.styleFrom(
            backgroundColor: NutritionPalette.emeraldDeep,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          child: const Text('Lưu'),
        ),
      ],
    );
  }
}
