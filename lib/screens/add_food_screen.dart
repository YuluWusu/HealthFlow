// ignore_for_file: use_key_in_widget_constructors

import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show FilteringTextInputFormatter;

import '../data/app_scope.dart';
import '../data/auth_scope.dart';
import '../data/nutrition_repository.dart';
import '../data/vietnam_food_source.dart';
import '../design_system/design_system.dart';
import '../models/ingredient.dart';
import '../models/meal_combo.dart';
import '../models/nutrition.dart';
import '../services/audio_service.dart';
import '../theme/food_images.dart';
import 'create_food_sheet.dart';
import 'food_groups_screen.dart';
import 'meal_photo_screen.dart';

// --- Local Emerald Glassmorphism palette (aligned with Home v2.4.0) ---
const Color _kBg = Color(0xFFF1F7F4);
const Color _kMintTint = Color(0xFFEAF7F1);
const Color _kEmerald = Color(0xFF10B981);
const Color _kEmeraldDeep = Color(0xFF047857);
const Color _kTeal = Color(0xFF0D9488);
const Color _kDanger = Color(0xFFEF4444);

// Context-aware helpers for full Light & Dark Mode
Color _bgOf(BuildContext context) =>
    HFColors.isDark(context) ? HFColors.darkBackground : _kBg;
Color _mintOf(BuildContext context) =>
    HFColors.isDark(context) ? const Color(0xFF1A3027) : _kMintTint;
Color _borderOf(BuildContext context) => HFColors.borderOf(context);
Color _surfaceOf(BuildContext context) => HFColors.surfaceOf(context);
Color _textPrimaryOf(BuildContext context) => HFColors.textPrimaryOf(context);
Color _textSecondaryOf(BuildContext context) => HFColors.textSecondaryOf(context);


// Mandatory Macro colors
const Color _kProtein = Color(0xFF10B981);
const Color _kProteinTint = Color(0xFFE6F7EF);
const Color _kCarb = Color(0xFF0EA5E9);
const Color _kCarbTint = Color(0xFFE6F4FE);
const Color _kFat = Color(0xFFF59E0B);
const Color _kFatTint = Color(0xFFFEF3E2);

// Accent colors
const Color _kHydration = Color(0xFF0EA5E9);
const Color _kHydrationTint = Color(0xFFE6F4FE);
const Color _kPurple = Color(0xFF8E6CEF);
const Color _kPurpleTint = Color(0xFFF0EAFE);

const LinearGradient _kEmeraldGradient = LinearGradient(
  colors: [_kEmerald, _kTeal],
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
);

List<BoxShadow> _cardShadow({double opacity = 0.05, double blur = 16}) => [
  BoxShadow(
    color: const Color(0xFF0F241D).withValues(alpha: opacity),
    blurRadius: blur,
    offset: const Offset(0, 6),
  ),
];

String _fmtNum(double v) => v % 1 == 0
    ? v.toInt().toString()
    : v.toStringAsFixed(1).replaceAll('.', ',');

Color _slotColor(MealSlot slot) => switch (slot) {
  MealSlot.breakfast => const Color(0xFFF59E0B),
  MealSlot.lunch => const Color(0xFF10B981),
  MealSlot.dinner => const Color(0xFF0EA5E9),
  MealSlot.snack => const Color(0xFF8E6CEF),
};

IconData _slotIcon(MealSlot slot) => switch (slot) {
  MealSlot.breakfast => Icons.wb_sunny_rounded,
  MealSlot.lunch => Icons.lunch_dining_rounded,
  MealSlot.dinner => Icons.nights_stay_rounded,
  MealSlot.snack => Icons.cookie_rounded,
};

({IconData icon, Color color, Color tint}) _categoryStyle(
  FoodCategory? category,
) {
  return switch (category) {
    null => (
      icon: Icons.grid_view_rounded,
      color: _kEmerald,
      tint: _kProteinTint,
    ),
    FoodCategory.vietnamese => (
      icon: Icons.ramen_dining_rounded,
      color: const Color(0xFF10B981),
      tint: const Color(0xFFE6F7EF),
    ),
    FoodCategory.asian => (
      icon: Icons.lunch_dining_rounded,
      color: const Color(0xFFF59E0B),
      tint: const Color(0xFFFEF3E2),
    ),
    FoodCategory.drink => (
      icon: Icons.local_cafe_rounded,
      color: const Color(0xFF0EA5E9),
      tint: const Color(0xFFE6F4FE),
    ),
    FoodCategory.other => (
      icon: Icons.eco_rounded,
      color: _kPurple,
      tint: _kPurpleTint,
    ),
  };
}

({IconData icon, Color color, Color tint}) _ingredientGroupStyle(String group) {
  final g = group.toLowerCase();
  if (g.contains('gia vị')) {
    return (
      icon: Icons.soup_kitchen_rounded,
      color: const Color(0xFFF59E0B),
      tint: const Color(0xFFFEF3E2),
    );
  }
  if (g.contains('trái cây') || g.contains('hoa quả')) {
    return (
      icon: Icons.apple_rounded,
      color: const Color(0xFFEF4444),
      tint: const Color(0xFFFEECEC),
    );
  }
  if (g.contains('rau') || g.contains('củ') || g.contains('nấm')) {
    return (
      icon: Icons.eco_rounded,
      color: const Color(0xFF10B981),
      tint: const Color(0xFFE6F7EF),
    );
  }
  if (g.contains('đạm') ||
      g.contains('thịt') ||
      g.contains('cá') ||
      g.contains('trứng') ||
      g.contains('hải sản')) {
    return (
      icon: Icons.set_meal_rounded,
      color: const Color(0xFF0D9488),
      tint: const Color(0xFFE6F7F5),
    );
  }
  if (g.contains('sữa') || g.contains('đồ uống') || g.contains('uống')) {
    return (
      icon: Icons.local_drink_rounded,
      color: const Color(0xFF0EA5E9),
      tint: const Color(0xFFE6F4FE),
    );
  }
  if (g.contains('tinh bột') ||
      g.contains('ngũ cốc') ||
      g.contains('cơm') ||
      g.contains('bún')) {
    return (
      icon: Icons.rice_bowl_rounded,
      color: const Color(0xFFF59E0B),
      tint: const Color(0xFFFEF3E2),
    );
  }
  if (g.contains('dầu') || g.contains('béo') || g.contains('hạt')) {
    return (
      icon: Icons.water_drop_rounded,
      color: _kPurple,
      tint: _kPurpleTint,
    );
  }
  return (
    icon: Icons.local_grocery_store_rounded,
    color: _kEmerald,
    tint: _kMintTint,
  );
}

/// Màn hình thêm món ăn vào nhật ký.
class AddFoodScreen extends StatefulWidget {
  /// Buổi ăn mặc định khi thêm món.
  final MealSlot initialSlot;

  /// Mở màn hình ở chế độ định lượng (gram).
  final bool initialByGrams;

  const AddFoodScreen({
    super.key,
    this.initialSlot = MealSlot.breakfast,
    this.initialByGrams = false,
  });

  @override
  State<AddFoodScreen> createState() => _AddFoodScreenState();
}

class _AddFoodScreenState extends State<AddFoodScreen> {
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocus = FocusNode();

  FoodCategory? _selectedCategory;
  MealSlot _selectedSlot = MealSlot.breakfast;

  /// `false`: ăn theo món (danh mục). `true`: ăn theo định lượng (gram).
  late bool _byGrams;
  String? _selectedGroup;
  String? _groupFilter; // id danh mục do người dùng tạo
  bool _searchFocused = false;

  @override
  void initState() {
    super.initState();
    _selectedSlot = widget.initialSlot;
    _byGrams = widget.initialByGrams;
    _searchFocus.addListener(() {
      if (mounted && _searchFocused != _searchFocus.hasFocus) {
        setState(() => _searchFocused = _searchFocus.hasFocus);
      }
    });
  }

  @override
  void dispose() {
    _searchFocus.dispose();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _openAiCamera(NutritionRepository nutrition) async {
    AudioService().playTap();
    final user = AuthScope.of(context, listen: false).currentUser;
    if (user == null) return;
    final picked = await Navigator.of(context).push<PhotoChoice>(
      MaterialPageRoute<PhotoChoice>(
        builder: (_) => MealPhotoScreen(nutrition: nutrition, userId: user.id),
      ),
    );
    if (picked == null || !mounted) return;
    await _openDetail(picked.food);
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final isLandscape =
        MediaQuery.orientationOf(context) == Orientation.landscape;

    return Scaffold(
      backgroundColor: _bgOf(context),
      appBar: AppBar(
        backgroundColor: _bgOf(context),
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leadingWidth: 56,
        leading: Padding(
          padding: const EdgeInsets.only(left: 12),
          child: Center(
            child: _SoftCircleButton(
              icon: Icons.arrow_back_ios_new_rounded,
              tooltip: 'Quay lại',
              onTap: () => Navigator.of(context).maybePop(),
            ),
          ),
        ),
        title: Text(
          'Thêm món ăn',
          style: TextStyle(
            fontSize: 19,
            fontWeight: FontWeight.w800,
            color: _textPrimaryOf(context),
            letterSpacing: -0.3,
          ),
        ),
        actions: [
          IconButton(
            onPressed: () => _openAiCamera(app.nutrition),
            tooltip: 'Nhận diện món ăn từ ảnh',
            icon: Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: _mintOf(context),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: _kEmerald.withValues(alpha: 0.25)),
              ),
              child: const Icon(
                Icons.camera_alt_rounded,
                size: 18,
                color: _kEmeraldDeep,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: TextButton.icon(
              onPressed: () => _createFood(app.nutrition),
              style: TextButton.styleFrom(
                backgroundColor: _kEmerald,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                minimumSize: const Size(0, 36),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              icon: const Icon(Icons.add_rounded, size: 17),
              label: const Text(
                'Tạo món',
                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ],
      ),
      body: ListenableBuilder(
        listenable: app.nutrition,
        builder: (context, _) {
          var foods = app.nutrition.search(
            keyword: _searchController.text,
            category: _selectedCategory,
          );
          final gid = _groupFilter;
          if (gid != null) {
            final ids = app.nutrition.groups
                .where((g) => g.id == gid)
                .expand((g) => g.foodIds)
                .toSet();
            foods = foods.where((f) => ids.contains(f.id)).toList();
          }

          final ingredients = app.nutrition.searchIngredients(
            keyword: _searchController.text,
            group: _selectedGroup,
          );

          final cartCount = app.nutrition.cartCount;

          final header = <Widget>[
            const SizedBox(height: 4),
            _buildModeToggle(),
            _buildSearchBar(app.nutrition),
            _byGrams ? _buildGroupChips() : _buildCircularCategories(),
            if (!_byGrams) ...[
              const SizedBox(height: 8),
              _buildMyGroupChips(app.nutrition),
            ],
            const SizedBox(height: 10),
            _buildSlotSelector(),
            const SizedBox(height: 8),
          ];

          final list = Expanded(
            child: _byGrams
                ? (ingredients.isEmpty
                      ? const _NoResult()
                      : ListView.builder(
                          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                          itemCount: ingredients.length,
                          itemBuilder: (context, index) {
                            final ing = ingredients[index];
                            return IngredientTile(
                              ingredient: ing,
                              onTap: () => _openGramSheet(ing),
                            );
                          },
                        ))
                : foods.isEmpty
                ? _NoResult(
                    onCreate: () => _createFood(
                      app.nutrition,
                      name: _searchController.text.trim(),
                    ),
                    keyword: _searchController.text.trim(),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                    itemCount: foods.length,
                    itemBuilder: (context, index) {
                      final food = foods[index];
                      return _FoodListTile(
                        food: food,
                        onTap: () => _openDetail(food),
                        onAdd: () => _openDetail(food),
                      );
                    },
                  ),
          );

          final cart = cartCount > 0
              ? _CartBar(
                  count: cartCount,
                  calories: app.nutrition.cartCalories,
                  onOpen: () => _openCart(app.nutrition),
                  onContinue: () => _commitCart(app.nutrition, _selectedSlot),
                )
              : null;

          if (isLandscape) {
            return Row(
              children: [
                SizedBox(
                  width: 340,
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: header,
                    ),
                  ),
                ),
                Container(width: 1, color: _borderOf(context)),
                Expanded(
                  child: Column(
                    children: [
                      list,
                      ?cart,
                    ],
                  ),
                ),
              ],
            );
          }

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ...header,
              list,
              ?cart,
            ],
          );
        },
      ),
    );
  }

  /// Công tắc 2 chế độ: Theo món ăn / Theo định lượng (g).
  Widget _buildModeToggle() {
    Widget seg(String label, IconData icon, bool value) {
      final selected = _byGrams == value;
      return Expanded(
        child: GestureDetector(
          onTap: () {
            AudioService().playTap();
            setState(() => _byGrams = value);
          },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOutCubic,
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
            decoration: BoxDecoration(
              gradient: selected ? _kEmeraldGradient : null,
              borderRadius: BorderRadius.circular(13),
              boxShadow: selected
                  ? [
                      BoxShadow(
                        color: _kEmerald.withValues(alpha: 0.28),
                        blurRadius: 10,
                        offset: const Offset(0, 3),
                      ),
                    ]
                  : null,
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  icon,
                  size: 16,
                  color: selected ? Colors.white : _textSecondaryOf(context),
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: selected ? Colors.white : _textSecondaryOf(context),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      child: Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: _surfaceOf(context),
          borderRadius: BorderRadius.circular(17),
          border: Border.all(color: _borderOf(context)),
          boxShadow: _cardShadow(opacity: 0.04, blur: 12),
        ),
        child: Row(
          children: [
            seg('Theo món ăn', Icons.restaurant_rounded, false),
            seg('Theo định lượng (g)', Icons.scale_rounded, true),
          ],
        ),
      ),
    );
  }

  /// Ô tìm kiếm bo tròn với viền/glow Emerald khi focus + nút camera AI.
  Widget _buildSearchBar(NutritionRepository nutrition) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        decoration: BoxDecoration(
          color: _surfaceOf(context),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: _searchFocused ? _kEmerald : _borderOf(context),
            width: _searchFocused ? 1.6 : 1,
          ),
          boxShadow: _searchFocused
              ? [
                  BoxShadow(
                    color: _kEmerald.withValues(alpha: 0.16),
                    blurRadius: 14,
                    offset: const Offset(0, 4),
                  ),
                ]
              : _cardShadow(opacity: 0.04, blur: 12),
        ),
        child: Row(
          children: [
            const SizedBox(width: 14),
            Icon(
              Icons.search_rounded,
              size: 21,
              color: _searchFocused ? _kEmerald : _textSecondaryOf(context),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                controller: _searchController,
                focusNode: _searchFocus,
                onChanged: (_) => setState(() {}),
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: _textPrimaryOf(context),
                ),
                decoration: InputDecoration(
                  hintText: _byGrams
                      ? 'Tìm nguyên liệu...'
                      : 'Tìm món ăn, thức uống...',
                  hintStyle: TextStyle(
                    fontSize: 13.5,
                    color: _textSecondaryOf(context),
                    fontWeight: FontWeight.w400,
                  ),
                  filled: false,
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(vertical: 13),
                  isDense: true,
                ),
              ),
            ),
            if (_searchController.text.isNotEmpty)
              IconButton(
                onPressed: () {
                  AudioService().playTap();
                  _searchController.clear();
                  setState(() {});
                },
                icon: Icon(
                  Icons.close_rounded,
                  size: 19,
                  color: _textSecondaryOf(context),
                ),
                tooltip: 'Xóa tìm kiếm',
                visualDensity: VisualDensity.compact,
              ),
            IconButton(
              onPressed: () => _openAiCamera(nutrition),
              tooltip: 'Tìm bằng ảnh AI',
              visualDensity: VisualDensity.compact,
              icon: const Icon(
                Icons.center_focus_strong_rounded,
                size: 20,
                color: _kEmerald,
              ),
            ),
            const SizedBox(width: 4),
          ],
        ),
      ),
    );
  }

  /// Hàng chip: màn dọc cuộn ngang; màn ngang xuống dòng.
  Widget _chipRow(double height, List<Widget> kids) {
    if (MediaQuery.orientationOf(context) == Orientation.landscape) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
        child: Wrap(spacing: 8, runSpacing: 8, children: kids),
      );
    }
    return SizedBox(
      height: height,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        children: kids,
      ),
    );
  }

  /// Nút danh mục tròn (Circular Category Buttons) cho chế độ Theo món ăn.
  Widget _buildCircularCategories() {
    final items = <FoodCategory?>[null, ...FoodCategory.values];
    final isLandscape =
        MediaQuery.orientationOf(context) == Orientation.landscape;

    final buttons = [
      for (final category in items)
        _CircularCategoryButton(
          label: category?.label ?? 'Tất cả',
          style: _categoryStyle(category),
          isSelected: _selectedCategory == category,
          onTap: () {
            AudioService().playTap();
            setState(() => _selectedCategory = category);
          },
        ),
    ];

    if (isLandscape) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
        child: Wrap(spacing: 12, runSpacing: 10, children: buttons),
      );
    }

    return SizedBox(
      height: 94,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: buttons.length,
        separatorBuilder: (_, _) => const SizedBox(width: 14),
        itemBuilder: (_, i) => buttons[i],
      ),
    );
  }

  /// Chip nhóm nguyên liệu (Tinh bột, Đạm, Rau củ...).
  Widget _buildGroupChips() {
    final groups = <String>[];
    for (final i in AppScope.of(context).nutrition.ingredients) {
      if (!groups.contains(i.group)) groups.add(i.group);
    }
    return _chipRow(40, [
      _CategoryChip(
        label: 'Tất cả',
        icon: Icons.grid_view_rounded,
        isSelected: _selectedGroup == null,
        onTap: () => setState(() => _selectedGroup = null),
      ),
      for (final g in groups)
        _CategoryChip(
          label: g,
          icon: _ingredientGroupStyle(g).icon,
          isSelected: _selectedGroup == g,
          onTap: () => setState(() => _selectedGroup = g),
        ),
    ]);
  }

  /// Nhập số gram của một nguyên liệu rồi bỏ vào giỏ.
  Future<void> _openGramSheet(Ingredient ingredient) async {
    final nutrition = AppScope.of(context, listen: false).nutrition;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => GramSheet(
        ingredient: ingredient,
        initialGrams: ingredient.isSeasoning ? 5 : 100,
        onAdd: (grams) => nutrition.addIngredientToCart(ingredient, grams),
      ),
    );
  }

  /// Danh mục do người dùng tạo (Cơm, Phở...); một món có thể thuộc nhiều danh mục.
  Widget _buildMyGroupChips(NutritionRepository nutrition) {
    final isLandscape =
        MediaQuery.orientationOf(context) == Orientation.landscape;
    final chips = <Widget>[
      InkWell(
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => FoodGroupsScreen(nutrition: nutrition),
          ),
        ),
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            color: _mintOf(context),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: _kEmerald.withValues(alpha: 0.3)),
          ),
          child: const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.folder_open_rounded, size: 15, color: _kEmeraldDeep),
              SizedBox(width: 6),
              Text(
                'Danh mục',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: _kEmeraldDeep,
                ),
              ),
            ],
          ),
        ),
      ),
      for (final g in nutrition.groups)
        GestureDetector(
          onTap: () => setState(
            () => _groupFilter = _groupFilter == g.id ? null : g.id,
          ),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(
              color: _groupFilter == g.id ? _kEmerald : _surfaceOf(context),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: _groupFilter == g.id ? _kEmerald : _borderOf(context),
              ),
            ),
            child: Text(
              g.name,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: _groupFilter == g.id ? Colors.white : _textSecondaryOf(context),
              ),
            ),
          ),
        ),
    ];

    if (isLandscape) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
        child: Wrap(spacing: 8, runSpacing: 8, children: chips),
      );
    }

    return SizedBox(
      height: 36,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: chips.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (_, i) => chips[i],
      ),
    );
  }

  Future<void> _createFood(
    NutritionRepository nutrition, {
    String name = '',
  }) async {
    final r = await showCreateFoodSheet(
      context,
      nutrition,
      initialName: name,
      slot: _selectedSlot,
    );
    if (r == null || !mounted) return;
    if (r.addNow) {
      nutrition.addToCart(r.food, portion: 1);
      await _commitCart(nutrition, _selectedSlot);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Đã lưu "${r.food.name}"')),
      );
    }
  }

  /// Chọn món sẽ được thêm vào bữa nào.
  Widget _buildSlotSelector() {
    final isLandscape =
        MediaQuery.orientationOf(context) == Orientation.landscape;
    final items = [
      for (final slot in MealSlot.values)
        _SlotChip(
          slot: slot,
          selected: _selectedSlot == slot,
          onTap: () {
            AudioService().playTap();
            setState(() => _selectedSlot = slot);
          },
        ),
    ];

    if (isLandscape) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Thêm vào:',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: _textSecondaryOf(context),
              ),
            ),
            const SizedBox(height: 6),
            Wrap(spacing: 8, runSpacing: 6, children: items),
          ],
        ),
      );
    }

    return SizedBox(
      height: 36,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        children: [
          Center(
            child: Padding(
              padding: EdgeInsets.only(right: 8),
              child: Text(
                'Thêm vào:',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: _textSecondaryOf(context),
                ),
              ),
            ),
          ),
          for (var i = 0; i < items.length; i++) ...[
            items[i],
            if (i < items.length - 1) const SizedBox(width: 8),
          ],
        ],
      ),
    );
  }

  /// Mở trang chi tiết; khi người dùng bỏ món vào giỏ, trang trả về bữa đã chọn.
  Future<void> _openDetail(FoodItem food) async {
    final slot = await Navigator.of(context).push<MealSlot>(
      MaterialPageRoute<MealSlot>(
        builder: (_) =>
            FoodDetailScreen(food: food, initialSlot: _selectedSlot),
      ),
    );
    if (slot != null && mounted) setState(() => _selectedSlot = slot);
  }

  /// Mở giỏ để chỉnh số phần; bấm "Tiếp tục" trong giỏ sẽ ghi vào bữa.
  Future<void> _openCart(NutritionRepository nutrition) async {
    final picked = await showModalBottomSheet<MealSlot>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) =>
          _CartSheet(nutrition: nutrition, initialSlot: _selectedSlot),
    );
    if (picked == null || !mounted) return;
    setState(() => _selectedSlot = picked);
    await _commitCart(nutrition, picked);
  }

  /// "Tiếp tục": ghi mọi món trong giỏ vào [slot] rồi quay về màn hình trước.
  Future<void> _commitCart(NutritionRepository nutrition, MealSlot slot) async {
    final user = AuthScope.of(context, listen: false).currentUser;
    if (user == null || nutrition.cartCount == 0) return;

    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final count = nutrition.cartCount;
    final calories = nutrition.cartCalories;
    final water = NutritionRepository.waterOf(nutrition.cart);

    await nutrition.commitCart(
      userId: user.id,
      slot: slot,
      calorieGoal: user.dailyCalorieGoal,
    );

    if (!mounted) return;
    navigator.pop();
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            'Đã thêm $count món vào ${slot.label.toLowerCase()} · $calories kcal'
            '${water > 0 ? ' · +$water ml nước' : ''}',
          ),
        ),
      );
  }
}

/// Nút tròn nhỏ mềm dùng cho Back button.
class _SoftCircleButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  final String tooltip;

  const _SoftCircleButton({
    required this.icon,
    required this.onTap,
    required this.tooltip,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: _surfaceOf(context),
        shape: CircleBorder(side: BorderSide(color: _borderOf(context))),
        child: InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: SizedBox(
            width: 38,
            height: 38,
            child: Icon(icon, size: 17, color: _textPrimaryOf(context)),
          ),
        ),
      ),
    );
  }
}

/// Nút danh mục hình tròn (Circular Category Button) với nhãn rõ ràng không tràn.
class _CircularCategoryButton extends StatelessWidget {
  final String label;
  final ({IconData icon, Color color, Color tint}) style;
  final bool isSelected;
  final VoidCallback onTap;

  const _CircularCategoryButton({
    required this.label,
    required this.style,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: SizedBox(
        width: 64,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              curve: Curves.easeOutCubic,
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: isSelected ? _kEmeraldGradient : null,
                color: isSelected ? null : _surfaceOf(context),
                border: Border.all(
                  color: isSelected ? _kEmerald : _borderOf(context),
                  width: isSelected ? 2 : 1,
                ),
                boxShadow: isSelected
                    ? [
                        BoxShadow(
                          color: _kEmerald.withValues(alpha: 0.28),
                          blurRadius: 12,
                          offset: const Offset(0, 4),
                        ),
                      ]
                    : _cardShadow(opacity: 0.04, blur: 10),
              ),
              child: Center(
                child: Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: isSelected
                        ? Colors.white.withValues(alpha: 0.18)
                        : style.tint,
                  ),
                  child: Icon(
                    style.icon,
                    size: 22,
                    color: isSelected ? Colors.white : style.color,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                color: isSelected ? _kEmeraldDeep : _textSecondaryOf(context),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Chip chọn nhóm nguyên liệu.
class _CategoryChip extends StatelessWidget {
  final String label;
  final IconData? icon;
  final bool isSelected;
  final VoidCallback onTap;

  const _CategoryChip({
    required this.label,
    this.icon,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isLandscape =
        MediaQuery.orientationOf(context) == Orientation.landscape;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        margin: EdgeInsets.only(right: isLandscape ? 0 : 8),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          gradient: isSelected ? _kEmeraldGradient : null,
          color: isSelected ? null : _surfaceOf(context),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: isSelected ? _kEmerald : _borderOf(context)),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: _kEmerald.withValues(alpha: 0.22),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  ),
                ]
              : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(
                icon,
                size: 14,
                color: isSelected ? Colors.white : _textSecondaryOf(context),
              ),
              const SizedBox(width: 5),
            ],
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: isSelected ? Colors.white : _textSecondaryOf(context),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Chip chọn buổi ăn kèm icon màu theo bữa.
class _SlotChip extends StatelessWidget {
  final MealSlot slot;
  final bool selected;
  final VoidCallback onTap;

  const _SlotChip({
    required this.slot,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = _slotColor(slot);
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? _kEmerald : _surfaceOf(context),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: selected ? _kEmerald : _borderOf(context)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              _slotIcon(slot),
              size: 14,
              color: selected ? Colors.white : color,
            ),
            const SizedBox(width: 5),
            Text(
              slot.label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: selected ? Colors.white : _textSecondaryOf(context),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Huy hiệu macro nhỏ gọn dùng chung cho món ăn, nguyên liệu & sheet.
class _MacroMiniChip extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  final Color tint;

  const _MacroMiniChip({
    required this.label,
    required this.value,
    required this.color,
    required this.tint,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: tint,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        '$label $value',
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }
}

/// Thẻ món ăn gọn gàng với FoodThumb 54x54, kcal, 3 chip macro P/C/F và nút +.
class _FoodListTile extends StatelessWidget {
  final FoodItem food;
  final VoidCallback onTap;
  final VoidCallback onAdd;

  const _FoodListTile({
    required this.food,
    required this.onTap,
    required this.onAdd,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: _surfaceOf(context),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _borderOf(context)),
        boxShadow: _cardShadow(opacity: 0.04, blur: 12),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(20),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 11, 10, 11),
            child: Row(
              children: [
                FoodThumb(
                  food: food,
                  size: 54,
                  radius: 16,
                  background: _mintOf(context),
                  fallback: const Icon(
                    Icons.restaurant_rounded,
                    color: _kEmerald,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        food.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: _textPrimaryOf(context),
                          height: 1.25,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(
                              text: '${food.calories} kcal',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                color: _kEmeraldDeep,
                              ),
                            ),
                            TextSpan(
                              text: ' · ${food.servingLabel}',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w500,
                                color: _textSecondaryOf(context),
                              ),
                            ),
                          ],
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 5,
                        runSpacing: 4,
                        children: [
                          _MacroMiniChip(
                            label: 'P',
                            value: '${_fmtNum(food.protein)}g',
                            color: _kProtein,
                            tint: _kProteinTint,
                          ),
                          _MacroMiniChip(
                            label: 'C',
                            value: '${_fmtNum(food.carbs)}g',
                            color: _kCarb,
                            tint: _kCarbTint,
                          ),
                          _MacroMiniChip(
                            label: 'F',
                            value: '${_fmtNum(food.fat)}g',
                            color: _kFat,
                            tint: _kFatTint,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Tooltip(
                  message: 'Chọn ${food.name}',
                  child: Material(
                    color: _mintOf(context),
                    shape: const CircleBorder(),
                    child: InkWell(
                      onTap: onAdd,
                      customBorder: const CircleBorder(),
                      child: const SizedBox(
                        width: 36,
                        height: 36,
                        child: Icon(
                          Icons.add_rounded,
                          color: _kEmeraldDeep,
                          size: 22,
                        ),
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

/// Thanh giỏ Emerald Glassmorphism ở cuối màn hình.
class _CartBar extends StatelessWidget {
  final int count;
  final int calories;
  final VoidCallback onOpen;
  final VoidCallback onContinue;

  const _CartBar({
    required this.count,
    required this.calories,
    required this.onOpen,
    required this.onContinue,
  });

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.of(context).padding.bottom;
    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
        child: Container(
          padding: EdgeInsets.fromLTRB(16, 12, 16, 12 + bottom),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.90),
            border: Border(top: BorderSide(color: _borderOf(context))),
            boxShadow: [
              BoxShadow(
                color: _kEmerald.withValues(alpha: 0.12),
                blurRadius: 20,
                offset: const Offset(0, -6),
              ),
            ],
          ),
          child: Row(
            children: [
              Expanded(
                child: InkWell(
                  onTap: onOpen,
                  borderRadius: BorderRadius.circular(14),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      children: [
                        Badge(
                          label: Text(
                            '$count',
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          backgroundColor: _kDanger,
                          child: Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: _mintOf(context),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: _kEmerald.withValues(alpha: 0.25),
                              ),
                            ),
                            child: const Icon(
                              Icons.shopping_basket_rounded,
                              color: _kEmeraldDeep,
                              size: 24,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '$calories kcal',
                                style: TextStyle(
                                  fontSize: 16.5,
                                  fontWeight: FontWeight.w800,
                                  color: _textPrimaryOf(context),
                                ),
                              ),
                              Text(
                                'Bấm để xem giỏ món',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: _textSecondaryOf(context),
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              _GradientButton(
                label: 'Tiếp tục',
                onTap: onContinue,
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 13,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Nút CTA gradient Emerald tái sử dụng.
class _GradientButton extends StatelessWidget {
  final String label;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;
  final double fontSize;
  final IconData? icon;

  const _GradientButton({
    required this.label,
    required this.onTap,
    this.padding = const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
    this.fontSize = 14.5,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    const radius = 16.0;
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(radius),
      child: Ink(
        decoration: BoxDecoration(
          gradient: enabled ? _kEmeraldGradient : null,
          color: enabled ? null : const Color(0xFFCBD8D2),
          borderRadius: BorderRadius.circular(radius),
          boxShadow: enabled
              ? [
                  BoxShadow(
                    color: _kEmerald.withValues(alpha: 0.28),
                    blurRadius: 12,
                    offset: const Offset(0, 5),
                  ),
                ]
              : null,
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(radius),
          child: Padding(
            padding: padding,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (icon != null) ...[
                  Icon(icon, size: 18, color: Colors.white),
                  const SizedBox(width: 7),
                ],
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: fontSize,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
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

/// Giỏ món (dạng sheet): chỉnh số phần, chọn bữa và bấm "Tiếp tục".
class _CartSheet extends StatefulWidget {
  final NutritionRepository nutrition;
  final MealSlot initialSlot;

  const _CartSheet({required this.nutrition, required this.initialSlot});

  @override
  State<_CartSheet> createState() => _CartSheetState();
}

class _CartSheetState extends State<_CartSheet> {
  late MealSlot _slot = widget.initialSlot;

  static double _down(double p) => p > 1 ? p - 1 : p - 0.5;
  static double _up(double p) => p >= 1 ? p + 1 : p + 0.5;

  static String _portionText(double p) {
    final n = p % 1 == 0
        ? '${p.toInt()}'
        : p.toStringAsFixed(1).replaceAll('.', ',');
    return '$n phần';
  }

  /// Nguyên liệu hiện số gram; món thường hiện số phần.
  static String _amountText(PortionedFood item) =>
      isIngredientFoodId(item.food.id)
      ? '${gramsOfPortion(item.portion)}g'
      : _portionText(item.portion);

  static double _stepDown(PortionedFood item) {
    if (!isIngredientFoodId(item.food.id)) return _down(item.portion);
    final g = gramsOfPortion(item.portion);
    return (g - gramStepDown(g)) / 100;
  }

  static double _stepUp(PortionedFood item) {
    if (!isIngredientFoodId(item.food.id)) return _up(item.portion);
    final g = gramsOfPortion(item.portion);
    return (g + gramStepUp(g)) / 100;
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);

    return ListenableBuilder(
      listenable: widget.nutrition,
      builder: (context, _) {
        final cart = widget.nutrition.cart;
        final water = NutritionRepository.waterOf(cart);
        final totalKcal = widget.nutrition.cartCalories;

        return Container(
          constraints: BoxConstraints(maxHeight: media.size.height * 0.82),
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
          decoration: BoxDecoration(
            color: _bgOf(context),
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 42,
                    height: 4,
                    decoration: BoxDecoration(
                      color: const Color(0xFFC5D5CE),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: _mintOf(context),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.shopping_basket_rounded,
                        size: 18,
                        color: _kEmeraldDeep,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Giỏ món (${cart.length})',
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              color: _textPrimaryOf(context),
                            ),
                          ),
                          if (cart.isNotEmpty)
                            Text(
                              'Tổng $totalKcal kcal',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: _kEmeraldDeep,
                              ),
                            ),
                        ],
                      ),
                    ),
                    if (cart.isNotEmpty)
                      TextButton(
                        onPressed: widget.nutrition.clearCart,
                        style: TextButton.styleFrom(
                          foregroundColor: _kDanger,
                        ),
                        child: const Text(
                          'Xóa hết',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                if (cart.isEmpty)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(vertical: 28),
                    decoration: BoxDecoration(
                      color: _surfaceOf(context),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: _borderOf(context)),
                    ),
                    child: Column(
                      children: [
                        Icon(
                          Icons.shopping_basket_outlined,
                          size: 36,
                          color: _textSecondaryOf(context),
                        ),
                        SizedBox(height: 8),
                        Text(
                          'Giỏ đang trống. Bấm + cạnh món để thêm.',
                          style: TextStyle(
                            color: _textSecondaryOf(context),
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: cart.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final item = cart[index];
                      final isIng = isIngredientFoodId(item.food.id);
                      final canDelete = _stepDown(item) <= 0;
                      return Container(
                        padding: const EdgeInsets.fromLTRB(10, 8, 8, 8),
                        decoration: BoxDecoration(
                          color: _surfaceOf(context),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: _borderOf(context)),
                        ),
                        child: Row(
                          children: [
                            if (isIng)
                              Container(
                                width: 42,
                                height: 42,
                                decoration: BoxDecoration(
                                  color: _mintOf(context),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: const Icon(
                                  Icons.scale_rounded,
                                  size: 20,
                                  color: _kEmeraldDeep,
                                ),
                              )
                            else
                              FoodThumb(
                                food: item.food,
                                size: 42,
                                radius: 12,
                                background: _mintOf(context),
                                fallback: const Icon(
                                  Icons.restaurant_rounded,
                                  size: 18,
                                  color: _kEmerald,
                                ),
                              ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    item.food.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w700,
                                      color: _textPrimaryOf(context),
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${item.calories} kcal · ${_amountText(item)}',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      color: _textSecondaryOf(context),
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            _RoundButton(
                              icon: canDelete
                                  ? Icons.delete_outline_rounded
                                  : Icons.remove_rounded,
                              iconColor: canDelete ? _kDanger : _kEmeraldDeep,
                              background: canDelete
                                  ? const Color(0xFFFEECEC)
                                  : _mintOf(context),
                              onTap: () => widget.nutrition.setCartPortion(
                                item.food.id,
                                _stepDown(item),
                              ),
                              tooltip: canDelete ? 'Xóa món' : 'Giảm',
                            ),
                            const SizedBox(width: 6),
                            _RoundButton(
                              icon: Icons.add_rounded,
                              onTap: () => widget.nutrition.setCartPortion(
                                item.food.id,
                                _stepUp(item),
                              ),
                              tooltip: 'Tăng',
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
                if (water > 0) ...[
                  const SizedBox(height: 10),
                  _WaterNote(
                    ml: water,
                    label: 'Đồ uống trong giỏ sẽ cộng $water ml vào nước uống.',
                  ),
                ],
                const SizedBox(height: 14),
                _SlotPicker(
                  selected: _slot,
                  onChanged: (slot) => setState(() => _slot = slot),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: _GradientButton(
                    label: 'Tiếp tục · ${_slot.label}',
                    onTap: cart.isEmpty
                        ? null
                        : () => Navigator.of(context).pop(_slot),
                    padding: const EdgeInsets.symmetric(vertical: 15),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Màn hình chi tiết món ăn với hero image, 3 vòng macro tròn, vi chất và nguyên liệu.
class FoodDetailScreen extends StatefulWidget {
  final FoodItem food;
  final MealSlot initialSlot;

  const FoodDetailScreen({
    super.key,
    required this.food,
    this.initialSlot = MealSlot.breakfast,
  });

  @override
  State<FoodDetailScreen> createState() => _FoodDetailScreenState();
}

class _FoodDetailScreenState extends State<FoodDetailScreen> {
  late MealSlot _slot = widget.initialSlot;

  /// Khẩu phần đang chọn: 1 phần hoặc 1/2 phần.
  double _portion = 1;

  /// Số lượng phần ăn.
  int _quantity = 1;

  /// Tổng khẩu phần = khẩu phần × số lượng.
  double get _totalPortion => _portion * _quantity;

  /// "1 phần (460g)" đã có sẵn số 1 ở đầu thì giữ nguyên, tránh hiện "1 1 phần".
  static final RegExp _leadingOne = RegExp(r'^1\s');

  static String _fullLabel(String serving) =>
      _leadingOne.hasMatch(serving) ? serving : '1 phần ($serving)';

  static String _halfLabel(String serving) => _leadingOne.hasMatch(serving)
      ? '1/2 ${serving.substring(2)}'
      : '1/2 phần ($serving)';

  @override
  Widget build(BuildContext context) {
    final food = widget.food;
    final catalogFood = food is CatalogFood ? food : null;
    final calories = (food.calories * _totalPortion).round();
    final protein = food.protein * _totalPortion;
    final carbs = food.carbs * _totalPortion;
    final fat = food.fat * _totalPortion;
    final sugar = food.sugar * _totalPortion;
    final salt = saltGramsOf(food.sodium * _totalPortion);
    final fiber = food.fiber * _totalPortion;
    final calcium = (catalogFood?.calcium ?? 0) * _totalPortion;
    final iron = (catalogFood?.iron ?? 0) * _totalPortion;
    final waterMl = (drinkMlOf(food) * _totalPortion).round();

    final macroKcal = math.max(1.0, protein * 4 + carbs * 4 + fat * 9);
    final proteinRatio = (protein * 4 / macroKcal).clamp(0.0, 1.0);
    final carbRatio = (carbs * 4 / macroKcal).clamp(0.0, 1.0);
    final fatRatio = (fat * 9 / macroKcal).clamp(0.0, 1.0);

    final hasMicros =
        sugar > 0 || salt > 0 || fiber > 0 || calcium > 0 || iron > 0;

    return Scaffold(
      backgroundColor: _bgOf(context),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: EdgeInsets.zero,
                children: [
                  _buildHero(context, food),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Badges row
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            _InfoBadge(
                              label: catalogFood != null &&
                                      catalogFood.group.isNotEmpty
                                  ? catalogFood.group
                                  : food.category.label,
                              color: _kEmeraldDeep,
                              tint: _mintOf(context),
                              icon: Icons.restaurant_menu_rounded,
                            ),
                            if (catalogFood?.vegetarian == true)
                              const _InfoBadge(
                                label: 'Chay',
                                color: _kEmerald,
                                tint: _kProteinTint,
                                icon: Icons.eco_rounded,
                              ),
                            _InfoBadge(
                              label: food.servingLabel,
                              color: _textSecondaryOf(context),
                              tint: _surfaceOf(context),
                              icon: Icons.scale_rounded,
                              bordered: true,
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        // Title + highlighted calories card
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Text(
                                food.name,
                                style: TextStyle(
                                  fontSize: 23,
                                  fontWeight: FontWeight.w800,
                                  color: _textPrimaryOf(context),
                                  height: 1.2,
                                  letterSpacing: -0.3,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 9,
                              ),
                              decoration: BoxDecoration(
                                gradient: _kEmeraldGradient,
                                borderRadius: BorderRadius.circular(16),
                                boxShadow: [
                                  BoxShadow(
                                    color: _kEmerald.withValues(alpha: 0.28),
                                    blurRadius: 12,
                                    offset: const Offset(0, 4),
                                  ),
                                ],
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(
                                    '$calories',
                                    style: const TextStyle(
                                      fontSize: 19,
                                      fontWeight: FontWeight.w800,
                                      color: Colors.white,
                                      height: 1.05,
                                    ),
                                  ),
                                  const Text(
                                    'kcal',
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w600,
                                      color: Colors.white70,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        // 3 Circular Macro Rings
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 16,
                          ),
                          decoration: BoxDecoration(
                            color: _surfaceOf(context),
                            borderRadius: BorderRadius.circular(22),
                            border: Border.all(color: _borderOf(context)),
                            boxShadow: _cardShadow(opacity: 0.04, blur: 14),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Padding(
                                padding: EdgeInsets.only(left: 4, bottom: 12),
                                child: Text(
                                  'Tỉ lệ năng lượng (Macro)',
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w800,
                                    color: _textPrimaryOf(context),
                                  ),
                                ),
                              ),
                              Row(
                                children: [
                                  Expanded(
                                    child: _MacroRingTile(
                                      label: 'Protein',
                                      grams: protein,
                                      ratio: proteinRatio,
                                      color: _kProtein,
                                      trackColor: _kProteinTint,
                                    ),
                                  ),
                                  Expanded(
                                    child: _MacroRingTile(
                                      label: 'Carbs',
                                      grams: carbs,
                                      ratio: carbRatio,
                                      color: _kCarb,
                                      trackColor: _kCarbTint,
                                    ),
                                  ),
                                  Expanded(
                                    child: _MacroRingTile(
                                      label: 'Fat',
                                      grams: fat,
                                      ratio: fatRatio,
                                      color: _kFat,
                                      trackColor: _kFatTint,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        if (waterMl > 0) ...[
                          const SizedBox(height: 12),
                          _WaterNote(ml: waterMl),
                        ],
                        // Micronutrients (CatalogFood or any food with data)
                        if (hasMicros) ...[
                          const SizedBox(height: 14),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: _surfaceOf(context),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(color: _borderOf(context)),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Vi chất dinh dưỡng',
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w800,
                                    color: _textPrimaryOf(context),
                                  ),
                                ),
                                const SizedBox(height: 10),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: [
                                    _MicroChip(
                                      label: 'Đường',
                                      value: '${_fmtNum(sugar)}g',
                                      color: const Color(0xFFF59E0B),
                                      tint: const Color(0xFFFEF3E2),
                                    ),
                                    _MicroChip(
                                      label: 'Muối',
                                      value: '${_fmtNum(salt)}g',
                                      color: const Color(0xFF0EA5E9),
                                      tint: const Color(0xFFE6F4FE),
                                    ),
                                    _MicroChip(
                                      label: 'Chất xơ',
                                      value: '${_fmtNum(fiber)}g',
                                      color: const Color(0xFF10B981),
                                      tint: const Color(0xFFE6F7EF),
                                    ),
                                    if (calcium > 0)
                                      _MicroChip(
                                        label: 'Canxi',
                                        value: '${calcium.round()}mg',
                                        color: _kPurple,
                                        tint: _kPurpleTint,
                                      ),
                                    if (iron > 0)
                                      _MicroChip(
                                        label: 'Sắt',
                                        value: '${_fmtNum(iron)}mg',
                                        color: _kDanger,
                                        tint: const Color(0xFFFEECEC),
                                      ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                        // Main ingredients for CatalogFood
                        if (catalogFood != null &&
                            catalogFood.ingredients.isNotEmpty) ...[
                          const SizedBox(height: 14),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: _surfaceOf(context),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(color: _borderOf(context)),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Nguyên liệu chính',
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w800,
                                    color: _textPrimaryOf(context),
                                  ),
                                ),
                                const SizedBox(height: 10),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: [
                                    for (final ing in catalogFood.ingredients)
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 6,
                                        ),
                                        decoration: BoxDecoration(
                                          color: _mintOf(context),
                                          borderRadius:
                                              BorderRadius.circular(12),
                                          border: Border.all(color: _borderOf(context)),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            const Icon(
                                              Icons.spa_rounded,
                                              size: 13,
                                              color: _kEmerald,
                                            ),
                                            const SizedBox(width: 5),
                                            Text(
                                              ing,
                                              style: TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w600,
                                                color: _textPrimaryOf(context),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                        const SizedBox(height: 18),
                        Text(
                          'Điều chỉnh khẩu phần',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: _textPrimaryOf(context),
                          ),
                        ),
                        const SizedBox(height: 10),
                        _PortionOption(
                          label: _fullLabel(food.servingLabel),
                          isSelected: _portion == 1,
                          onTap: () => setState(() => _portion = 1),
                        ),
                        const SizedBox(height: 8),
                        _PortionOption(
                          label: _halfLabel(food.servingLabel),
                          isSelected: _portion == 0.5,
                          onTap: () => setState(() => _portion = 0.5),
                        ),
                        const SizedBox(height: 8),
                        _QuantityRow(
                          quantity: _quantity,
                          onDecrease: _quantity > 1
                              ? () => setState(() => _quantity -= 1)
                              : null,
                          onIncrease: _quantity < 10
                              ? () => setState(() => _quantity += 1)
                              : null,
                        ),
                        const SizedBox(height: 18),
                        _SlotPicker(
                          selected: _slot,
                          onChanged: (slot) => setState(() => _slot = slot),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            _buildBottomBar(context, calories),
          ],
        ),
      ),
    );
  }

  /// Ảnh bìa lớn (height 250) với gradient scrim dưới và nút tròn frosted Back/Favorite.
  Widget _buildHero(BuildContext context, FoodItem food) {
    return SizedBox(
      height: 250,
      width: double.infinity,
      child: Stack(
        fit: StackFit.expand,
        children: [
          FoodThumb(
            food: food,
            size: 250,
            width: double.infinity,
            radius: 0,
            cacheWidth: 1080,
            background: const Color(0xFF7FC79C),
            fallback: const Icon(
              Icons.ramen_dining_rounded,
              size: 96,
              color: Colors.white30,
            ),
          ),
          // Subtle bottom gradient scrim
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: 90,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.transparent,
                    _textPrimaryOf(context).withValues(alpha: 0.42),
                  ],
                ),
              ),
            ),
          ),
          // Top frosted action buttons
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              child: Align(
                alignment: Alignment.topCenter,
                child: Row(
                  children: [
                    _FrostedCircleButton(
                      icon: Icons.arrow_back_ios_new_rounded,
                      onTap: () => Navigator.of(context).maybePop(),
                      tooltip: 'Quay lại',
                    ),
                    const Spacer(),
                    Builder(
                      builder: (context) {
                        final nutrition = AppScope.of(
                          context,
                          listen: false,
                        ).nutrition;
                        return ListenableBuilder(
                          listenable: nutrition,
                          builder: (context, _) {
                            final fav = nutrition.isFavorite(food.id);
                            return _FrostedCircleButton(
                              icon: fav
                                  ? Icons.favorite_rounded
                                  : Icons.favorite_border_rounded,
                              iconColor: fav ? _kDanger : _textPrimaryOf(context),
                              onTap: () {
                                nutrition.toggleFavorite(food);
                                ScaffoldMessenger.of(context)
                                  ..hideCurrentSnackBar()
                                  ..showSnackBar(
                                    SnackBar(
                                      behavior: SnackBarBehavior.floating,
                                      duration: const Duration(seconds: 2),
                                      content: Text(
                                        fav
                                            ? 'Đã bỏ ${food.name} khỏi yêu thích.'
                                            : 'Đã thêm ${food.name} vào yêu thích.',
                                      ),
                                    ),
                                  );
                              },
                              tooltip: fav ? 'Bỏ yêu thích' : 'Yêu thích',
                            );
                          },
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBottomBar(BuildContext context, int calories) {
    return Container(
      padding: EdgeInsets.fromLTRB(
        16,
        12,
        16,
        12 + MediaQuery.of(context).padding.bottom,
      ),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.96),
        border: Border(top: BorderSide(color: _borderOf(context))),
        boxShadow: [
          BoxShadow(
            color: _textPrimaryOf(context).withValues(alpha: 0.06),
            blurRadius: 16,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SizedBox(
        width: double.infinity,
        child: _GradientButton(
          label: 'Thêm vào ${_slot.label.toLowerCase()} · $calories kcal',
          icon: Icons.add_circle_outline_rounded,
          onTap: _addToCart,
          padding: const EdgeInsets.symmetric(vertical: 15, horizontal: 16),
          fontSize: 15,
        ),
      ),
    );
  }

  /// Bỏ món vào giỏ rồi quay lại danh sách, trả về bữa đã chọn.
  void _addToCart() {
    AppScope.of(context).nutrition.addToCart(
      widget.food,
      portion: _totalPortion,
    );
    Navigator.of(context).pop(_slot);
  }
}

/// Nút tròn kính mờ (frosted glass) trên nền ảnh hero.
class _FrostedCircleButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  final String tooltip;
  final Color? iconColor;

  const _FrostedCircleButton({
    required this.icon,
    required this.onTap,
    required this.tooltip,
    this.iconColor,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: ClipOval(
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
          child: Material(
            color: Colors.white.withValues(alpha: 0.84),
            shape: CircleBorder(
              side: BorderSide(color: Colors.white.withValues(alpha: 0.65)),
            ),
            child: InkWell(
              onTap: onTap,
              customBorder: const CircleBorder(),
              child: SizedBox(
                width: 42,
                height: 42,
                child: Icon(icon, size: 19, color: iconColor ?? _textPrimaryOf(context)),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _InfoBadge extends StatelessWidget {
  final String label;
  final Color color;
  final Color tint;
  final IconData icon;
  final bool bordered;

  const _InfoBadge({
    required this.label,
    required this.color,
    required this.tint,
    required this.icon,
    this.bordered = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: tint,
        borderRadius: BorderRadius.circular(20),
        border: bordered ? Border.all(color: _borderOf(context)) : null,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class _MicroChip extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  final Color tint;

  const _MicroChip({
    required this.label,
    required this.value,
    required this.color,
    required this.tint,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: tint,
        borderRadius: BorderRadius.circular(12),
      ),
      child: RichText(
        text: TextSpan(
          style: const TextStyle(fontFamily: 'BeVietnamPro'),
          children: [
            TextSpan(
              text: '$label ',
              style: TextStyle(
                fontSize: 11.5,
                color: _textSecondaryOf(context),
                fontWeight: FontWeight.w600,
              ),
            ),
            TextSpan(
              text: value,
              style: TextStyle(
                fontSize: 12,
                color: color,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Vòng tròn Macro sử dụng CustomPainter với hoạt ảnh hữu hạn (TweenAnimationBuilder).
class _MacroRingTile extends StatelessWidget {
  final String label;
  final double grams;
  final double ratio;
  final Color color;
  final Color trackColor;

  const _MacroRingTile({
    required this.label,
    required this.grams,
    required this.ratio,
    required this.color,
    required this.trackColor,
  });

  @override
  Widget build(BuildContext context) {
    final disableAnim = MediaQuery.disableAnimationsOf(context);
    final pct = (ratio * 100).round();

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: 74,
          height: 74,
          child: TweenAnimationBuilder<double>(
            tween: Tween<double>(begin: disableAnim ? ratio : 0, end: ratio),
            duration: disableAnim
                ? Duration.zero
                : const Duration(milliseconds: 550),
            curve: Curves.easeOutCubic,
            builder: (context, value, _) {
              return CustomPaint(
                painter: _MacroRingPainter(
                  progress: value,
                  color: color,
                  trackColor: trackColor,
                  strokeWidth: 7.5,
                ),
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '${grams.toStringAsFixed(grams % 1 == 0 ? 0 : 1)}g',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: color,
                          height: 1.05,
                        ),
                      ),
                      Text(
                        '$pct%',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          color: _textSecondaryOf(context),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 8),
        Text(
          label,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: _textPrimaryOf(context),
          ),
        ),
      ],
    );
  }
}

class _MacroRingPainter extends CustomPainter {
  final double progress;
  final Color color;
  final Color trackColor;
  final double strokeWidth;

  const _MacroRingPainter({
    required this.progress,
    required this.color,
    required this.trackColor,
    required this.strokeWidth,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) - strokeWidth) / 2;

    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;
    canvas.drawCircle(center, radius, trackPaint);

    final sweep = (progress.clamp(0.0, 1.0)) * 2 * math.pi;
    if (sweep <= 0) return;

    final arcPaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = strokeWidth;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      sweep,
      false,
      arcPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _MacroRingPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.color != color ||
      oldDelegate.trackColor != trackColor ||
      oldDelegate.strokeWidth != strokeWidth;
}

/// Ghi chú: đồ uống này sẽ được cộng vào mục "Nước uống" của ngày.
class _WaterNote extends StatelessWidget {
  final int ml;
  final String? label;

  const _WaterNote({required this.ml, this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: _kHydrationTint,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _kHydration.withValues(alpha: 0.25)),
      ),
      child: Row(
        children: [
          const Icon(Icons.water_drop_rounded, size: 17, color: _kHydration),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              label ?? 'Cộng $ml ml vào nước uống hôm nay',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: _kHydration,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Một lựa chọn khẩu phần.
class _PortionOption extends StatelessWidget {
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  const _PortionOption({
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: isSelected ? _mintOf(context) : _surfaceOf(context),
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isSelected ? _kEmerald : _borderOf(context),
              width: isSelected ? 1.6 : 1,
            ),
          ),
          child: Row(
            children: [
              Icon(
                isSelected
                    ? Icons.check_circle_rounded
                    : Icons.radio_button_unchecked_rounded,
                size: 21,
                color: isSelected ? _kEmerald : _textSecondaryOf(context),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: isSelected ? _textPrimaryOf(context) : _textSecondaryOf(context),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Dòng chọn số lượng phần ăn.
class _QuantityRow extends StatelessWidget {
  final int quantity;
  final VoidCallback? onDecrease;
  final VoidCallback? onIncrease;

  const _QuantityRow({
    required this.quantity,
    this.onDecrease,
    this.onIncrease,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 10),
      decoration: BoxDecoration(
        color: _surfaceOf(context),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _borderOf(context)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              'Số lượng',
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: _textPrimaryOf(context),
              ),
            ),
          ),
          _RoundButton(
            icon: Icons.remove_rounded,
            onTap: onDecrease,
            tooltip: 'Giảm số lượng',
          ),
          SizedBox(
            width: 44,
            child: Text(
              '$quantity',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 15.5,
                fontWeight: FontWeight.w800,
                color: _textPrimaryOf(context),
              ),
            ),
          ),
          _RoundButton(
            icon: Icons.add_rounded,
            onTap: onIncrease,
            tooltip: 'Tăng số lượng',
          ),
        ],
      ),
    );
  }
}

/// Nút tròn nhỏ dùng cho bộ tăng/giảm số lượng.
class _RoundButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onTap;
  final String tooltip;
  final Color? iconColor;
  final Color? background;

  const _RoundButton({
    required this.icon,
    required this.onTap,
    required this.tooltip,
    this.iconColor,
    this.background,
  });

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;

    return Tooltip(
      message: tooltip,
      child: Material(
        color: enabled ? (background ?? _mintOf(context)) : Color(0xFFEEF2F0),
        shape: const CircleBorder(),
        child: InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: SizedBox(
            width: 34,
            height: 34,
            child: Icon(
              icon,
              size: 18,
              color: enabled ? (iconColor ?? _kEmeraldDeep) : _textSecondaryOf(context),
            ),
          ),
        ),
      ),
    );
  }
}

/// Chọn buổi ăn sẽ thêm món vào.
class _SlotPicker extends StatelessWidget {
  final MealSlot selected;
  final ValueChanged<MealSlot> onChanged;

  const _SlotPicker({required this.selected, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Thêm vào bữa',
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w800,
            color: _textPrimaryOf(context),
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final slot in MealSlot.values)
              _SlotChip(
                slot: slot,
                selected: selected == slot,
                onTap: () => onChanged(slot),
              ),
          ],
        ),
      ],
    );
  }
}

/// Trạng thái không tìm thấy món nào. Cuộn được để không tràn khi bàn phím mở.
class _NoResult extends StatelessWidget {
  const _NoResult({this.onCreate, this.keyword = ''});

  final VoidCallback? onCreate;
  final String keyword;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) => SingleChildScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: box.maxHeight),
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 68,
                    height: 68,
                    decoration: BoxDecoration(
                      color: _mintOf(context),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.search_off_rounded,
                      size: 34,
                      color: _kEmerald,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Không tìm thấy món ăn phù hợp.\nHãy thử từ khóa hoặc nhóm khác.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13.5,
                      height: 1.5,
                      color: _textSecondaryOf(context),
                    ),
                  ),
                  if (onCreate != null) ...[
                    const SizedBox(height: 16),
                    _GradientButton(
                      label: keyword.isEmpty
                          ? 'Tạo món mới'
                          : 'Tạo món "$keyword"',
                      icon: Icons.add_rounded,
                      onTap: onCreate,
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

/// Một dòng nguyên liệu trong chế độ "Theo định lượng".
class IngredientTile extends StatelessWidget {
  final Ingredient ingredient;
  final VoidCallback onTap;

  const IngredientTile({
    super.key,
    required this.ingredient,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final style = _ingredientGroupStyle(ingredient.group);
    final saltRounded = double.parse(
      saltGramsOf(ingredient.sodium).toStringAsFixed(1),
    );

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: _surfaceOf(context),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _borderOf(context)),
        boxShadow: _cardShadow(opacity: 0.04, blur: 12),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(20),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 11, 10, 11),
            child: Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: style.tint,
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: Icon(style.icon, color: style.color, size: 24),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        ingredient.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: _textPrimaryOf(context),
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '${ingredient.calories.round()} kcal / 100g · ${ingredient.group}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: _kEmeraldDeep,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 5,
                        runSpacing: 4,
                        children: [
                          _MacroMiniChip(
                            label: 'P',
                            value: '${_fmtNum(ingredient.protein)}g',
                            color: _kProtein,
                            tint: _kProteinTint,
                          ),
                          _MacroMiniChip(
                            label: 'C',
                            value: '${_fmtNum(ingredient.carbs)}g',
                            color: _kCarb,
                            tint: _kCarbTint,
                          ),
                          _MacroMiniChip(
                            label: 'F',
                            value: '${_fmtNum(ingredient.fat)}g',
                            color: _kFat,
                            tint: _kFatTint,
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Đường ${_fmtNum(ingredient.sugar)}g · '
                        'Muối ${_fmtNum(saltRounded)}g · '
                        'Xơ ${_fmtNum(ingredient.fiber)}g',
                        style: TextStyle(
                          fontSize: 10.5,
                          color: _textSecondaryOf(context),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Tooltip(
                  message: 'Nhập số gram ${ingredient.name}',
                  child: Material(
                    color: _mintOf(context),
                    shape: const CircleBorder(),
                    child: InkWell(
                      onTap: onTap,
                      customBorder: const CircleBorder(),
                      child: const SizedBox(
                        width: 36,
                        height: 36,
                        child: Icon(
                          Icons.add_rounded,
                          color: _kEmeraldDeep,
                          size: 22,
                        ),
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

/// Bảng nhập số gram: gõ trực tiếp hoặc chọn nhanh, kcal và macro tính ngay.
class GramSheet extends StatefulWidget {
  final Ingredient ingredient;
  final int initialGrams;
  final void Function(int grams) onAdd;

  const GramSheet({
    super.key,
    required this.ingredient,
    required this.onAdd,
    this.initialGrams = 100,
  });

  @override
  State<GramSheet> createState() => GramSheetState();
}

class GramSheetState extends State<GramSheet> {
  late final TextEditingController _controller = TextEditingController(
    text: '${widget.initialGrams}',
  );

  static const _quickDefault = [50, 100, 150, 200, 300];
  static const _quickSeasoning = [2, 5, 10, 15, 20];

  /// Gia vị dùng rất ít nên chọn nhanh theo vài gram thay vì hàng trăm gram.
  List<int> get _quick =>
      widget.ingredient.isSeasoning ? _quickSeasoning : _quickDefault;

  int get _grams => int.tryParse(_controller.text.trim()) ?? 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _set(int grams) {
    _controller.text = '$grams';
    _controller.selection = TextSelection.collapsed(
      offset: _controller.text.length,
    );
    setState(() {});
  }

  static String _n(double v) => v.toStringAsFixed(1).replaceAll('.', ',');

  @override
  Widget build(BuildContext context) {
    final ing = widget.ingredient;
    final g = _grams;
    final bottom = MediaQuery.of(context).viewInsets.bottom;
    final style = _ingredientGroupStyle(ing.group);

    return Padding(
      padding: EdgeInsets.only(bottom: bottom),
      child: Container(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 18),
        decoration: BoxDecoration(
          color: _surfaceOf(context),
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
                    width: 42,
                    height: 4,
                    decoration: BoxDecoration(
                      color: const Color(0xFFC5D5CE),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(
                        color: style.tint,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(style.icon, color: style.color, size: 24),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            ing.name,
                            style: TextStyle(
                              fontSize: 17.5,
                              fontWeight: FontWeight.w800,
                              color: _textPrimaryOf(context),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${ing.calories.round()} kcal / 100g · ${ing.group}',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: _textSecondaryOf(context),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _controller,
                  autofocus: true,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  onChanged: (_) => setState(() {}),
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: _textPrimaryOf(context),
                  ),
                  decoration: InputDecoration(
                    labelText: 'Khối lượng',
                    labelStyle: TextStyle(color: _textSecondaryOf(context)),
                    suffixText: 'g',
                    suffixStyle: const TextStyle(
                      fontWeight: FontWeight.w800,
                      color: _kEmeraldDeep,
                    ),
                    filled: true,
                    fillColor: _bgOf(context),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide(color: _borderOf(context)),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide(color: _borderOf(context)),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: const BorderSide(color: _kEmerald, width: 1.6),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final q in _quick)
                      GestureDetector(
                        onTap: () => _set(q),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 140),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: g == q ? _kEmerald : _mintOf(context),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: g == q ? _kEmerald : _borderOf(context),
                            ),
                          ),
                          child: Text(
                            '${q}g',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: g == q ? Colors.white : _kEmeraldDeep,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                if (ing.isSeasoning) ...[
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Icon(
                        Icons.info_outline_rounded,
                        size: 14,
                        color: _textSecondaryOf(context),
                      ),
                      SizedBox(width: 6),
                      Text(
                        '1 muỗng cà phê ≈ 5g · 1 muỗng canh ≈ 15g',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: _textSecondaryOf(context),
                        ),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 16),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: _mintOf(context),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: _kEmerald.withValues(alpha: 0.25),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            '${ing.caloriesFor(g)} kcal',
                            style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                              color: _kEmeraldDeep,
                            ),
                          ),
                          const Spacer(),
                          Text(
                            'Cho ${g}g',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: _textSecondaryOf(context),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          _MacroMiniChip(
                            label: 'P',
                            value: '${_n(ing.proteinFor(g))}g',
                            color: _kProtein,
                            tint: _surfaceOf(context),
                          ),
                          _MacroMiniChip(
                            label: 'C',
                            value: '${_n(ing.carbsFor(g))}g',
                            color: _kCarb,
                            tint: _surfaceOf(context),
                          ),
                          _MacroMiniChip(
                            label: 'F',
                            value: '${_n(ing.fatFor(g))}g',
                            color: _kFat,
                            tint: _surfaceOf(context),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Đường ${_n(ing.sugarFor(g))}g · '
                        'Muối ${_n(saltGramsOf(ing.sodiumFor(g)))}g · '
                        'Xơ ${_n(ing.fiberFor(g))}g',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w500,
                          color: _textSecondaryOf(context),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: _GradientButton(
                    label: g <= 0 ? 'Nhập số gram' : 'Thêm vào giỏ · ${g}g',
                    icon: g <= 0 ? null : Icons.add_circle_outline_rounded,
                    onTap: g <= 0
                        ? null
                        : () {
                            widget.onAdd(g);
                            Navigator.of(context).pop();
                          },
                    padding: const EdgeInsets.symmetric(vertical: 15),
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
