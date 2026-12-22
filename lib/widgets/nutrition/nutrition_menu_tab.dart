import 'dart:async';
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show HapticFeedback;

import '../../data/auth_scope.dart';
import '../../data/nutrition_repository.dart';
import '../../data/usda_food_service.dart';
import '../../data/vietnam_food_source.dart';
import '../../features/meal_planner/widgets/smart_meal_planner_promo_card.dart';
import '../../models/ingredient.dart';
import '../../models/meal_combo.dart';
import '../../models/nutrition.dart';
import '../../screens/add_food_screen.dart' show GramSheet, IngredientTile;
import '../../screens/meal_photo_screen.dart';
import '../../screens/recipe_builder_screen.dart';
import '../../theme/food_images.dart';
import 'nutrition_design_system.dart';
import 'nutrition_food_sheet.dart';

enum _MenuSource { all, vietnam, world, drink, homemade }

/// Tab Thực đơn (Emerald Glassmorphism v2.4):
/// giữ nguyên 100% logic tìm kiếm, lọc món Việt/Tây/Đồ uống/Tự nấu, tra cứu
/// USDA, nhận diện món từ ảnh AI, chế độ định lượng (g), giỏ món, combo và ăn lại.
class NutritionMenuTab extends StatefulWidget {
  const NutritionMenuTab({super.key, required this.nutrition});

  final NutritionRepository nutrition;

  @override
  State<NutritionMenuTab> createState() => _NutritionMenuTabState();
}

class _NutritionMenuTabState extends State<NutritionMenuTab>
    with AutomaticKeepAliveClientMixin {
  static const _worldExamples = [
    'chicken breast',
    'salmon',
    'oatmeal',
    'banana',
    'greek yogurt',
    'avocado',
  ];

  final _controller = TextEditingController();
  final _searchFocus = FocusNode();
  Timer? _debounce;

  _MenuSource _source = _MenuSource.all;

  /// `true`: ăn theo định lượng (gram).
  bool _byGrams = false;
  String? _ingGroup;
  String? _group;
  bool? _vegetarian;
  MealSlot _slot = mealSlotForNow();

  List<CatalogFood> _usda = const [];
  bool _loading = false;
  String? _error;
  bool _searchFocused = false;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _searchFocus.addListener(_onSearchFocusChanged);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchFocus
      ..removeListener(_onSearchFocusChanged)
      ..dispose();
    _controller.dispose();
    super.dispose();
  }

  void _onSearchFocusChanged() {
    final focused = _searchFocus.hasFocus;
    if (focused != _searchFocused && mounted) {
      setState(() => _searchFocused = focused);
    }
  }

  String get _query => _controller.text.trim();

  bool get _wantsUsda =>
      !_byGrams &&
      (_source == _MenuSource.all || _source == _MenuSource.world) &&
      _query.length >= 2;

  void _onQueryChanged(String _) {
    setState(() {});
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 500), _runUsda);
  }

  Future<void> _runUsda() async {
    final q = _query;
    if (!_wantsUsda) {
      if (mounted) {
        setState(() {
          _usda = const [];
          _loading = false;
          _error = null;
        });
      }
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final result = await widget.nutrition.searchUsda(q);
      if (!mounted || _query != q) return;
      setState(() {
        _usda = result;
        _loading = false;
      });
    } on UsdaException catch (e) {
      if (!mounted || _query != q) return;
      setState(() {
        _usda = const [];
        _loading = false;
        _error = e.message;
      });
    } catch (_) {
      if (!mounted || _query != q) return;
      setState(() {
        _usda = const [];
        _loading = false;
        _error = 'Có lỗi khi tra cứu thực phẩm quốc tế.';
      });
    }
  }

  Future<void> _searchByPhoto() async {
    final auth = AuthScope.of(context, listen: false);
    final user = auth.currentUser;
    if (user == null) return;
    final picked = await Navigator.of(context).push<PhotoChoice>(
      MaterialPageRoute<PhotoChoice>(
        builder: (_) => MealPhotoScreen(
          nutrition: widget.nutrition,
          userId: user.id,
        ),
      ),
    );
    if (!mounted || picked == null || auth.currentUser?.id != user.id) return;
    await showNutritionFoodSheet(
      context,
      food: picked.food,
      initialSlot: _slot,
      nutrition: widget.nutrition,
      photoPath: picked.path,
    );
  }

  void _setSource(_MenuSource source) {
    setState(() {
      _source = source;
      if (source != _MenuSource.all && source != _MenuSource.vietnam) {
        _group = null;
        _vegetarian = null;
      }
    });
    _runUsda();
  }

  List<String> get _groups {
    final seen = <String>[];
    for (final food in widget.nutrition.catalog) {
      if (food is CatalogFood &&
          food.source == FoodSource.vietnam &&
          food.category == FoodCategory.vietnamese &&
          food.group.isNotEmpty &&
          !seen.contains(food.group)) {
        seen.add(food.group);
      }
    }
    return seen;
  }

  List<FoodItem> get _vietnamese {
    final list = widget.nutrition.search(
      keyword: _query,
      category: FoodCategory.vietnamese,
    );
    return list.where((food) {
      if (food is! CatalogFood) return _group == null && _vegetarian == null;
      if (_group != null && food.group != _group) return false;
      if (_vegetarian != null && food.vegetarian != _vegetarian) return false;
      return true;
    }).toList();
  }

  List<FoodItem> get _homemadeFoods {
    final q = _query.toLowerCase();
    return [
      for (final r in widget.nutrition.recipes)
        if (q.isEmpty || r.name.toLowerCase().contains(q)) r.toFoodItem(),
    ];
  }

  Future<void> _openRecipeBuilder() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => RecipeBuilderScreen(nutrition: widget.nutrition),
      ),
    );
    if (mounted) setState(() {});
  }

  List<FoodItem> get _world {
    final offline = widget.nutrition
        .search(keyword: _query)
        .where((food) => food.category != FoodCategory.vietnamese)
        .where((food) {
      if (_source == _MenuSource.drink) {
        return food.category == FoodCategory.drink;
      }
      if (_source == _MenuSource.world) {
        return food.category != FoodCategory.drink;
      }
      // Xem tất cả: 200 đồ uống Việt chỉ hiện ở ô "Đồ uống" (hoặc khi đang tìm).
      return _query.isNotEmpty ||
          !(food is CatalogFood && food.source == FoodSource.vietnam);
    });
    final names = offline.map((f) => f.name.toLowerCase()).toSet();
    return [
      ...offline,
      ..._usda.where((f) => !names.contains(f.name.toLowerCase())),
    ];
  }

  Future<void> _openGramSheet(Ingredient ingredient) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => GramSheet(
        ingredient: ingredient,
        initialGrams: ingredient.isSeasoning ? 5 : 100,
        onAdd: (grams) {
          HapticFeedback.selectionClick();
          widget.nutrition.addIngredientToCart(ingredient, grams);
        },
      ),
    );
  }

  String _addedMessage(String what, MealSlot slot) {
    final base = 'Đã thêm $what vào ${slot.label.toLowerCase()}';
    if (widget.nutrition.isToday) return '$base.';
    return '$base · ${formatNutritionDay(widget.nutrition.selectedDay)}.';
  }

  void _addToCart(FoodItem food) {
    HapticFeedback.selectionClick();
    widget.nutrition.addToCart(food);
  }

  Future<void> _commitCart(MealSlot slot) async {
    final user = AuthScope.of(context, listen: false).currentUser;
    if (user == null) return;
    final messenger = ScaffoldMessenger.of(context);
    final n = widget.nutrition;
    final count = n.cartCount;
    await n.commitCart(
      userId: user.id,
      slot: slot,
      calorieGoal: user.dailyCalorieGoal,
    );
    _showMenuToast(messenger, _addedMessage('$count món', slot));
  }

  Future<void> _openCart() async {
    final picked = await showModalBottomSheet<MealSlot>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _NutritionCartSheet(
        nutrition: widget.nutrition,
        initialSlot: _slot,
      ),
    );
    if (picked == null || !mounted) return;
    setState(() => _slot = picked);
    await _commitCart(picked);
  }

  Future<void> _repeatPrevious() async {
    final user = AuthScope.of(context, listen: false).currentUser;
    if (user == null) return;
    final messenger = ScaffoldMessenger.of(context);
    final slot = _slot;
    final count = await widget.nutrition.repeatPreviousDay(
      userId: user.id,
      slot: slot,
      calorieGoal: user.dailyCalorieGoal,
    );
    if (count > 0) _showMenuToast(messenger, _addedMessage('$count món', slot));
  }

  Future<void> _addCombo(MealCombo combo) async {
    final user = AuthScope.of(context, listen: false).currentUser;
    if (user == null) return;
    final messenger = ScaffoldMessenger.of(context);
    final slot = _slot;
    await widget.nutrition.addCombo(
      userId: user.id,
      combo: combo,
      slot: slot,
      calorieGoal: user.dailyCalorieGoal,
    );
    _showMenuToast(messenger, _addedMessage('combo ${combo.name}', slot));
  }

  Future<void> _confirmDeleteCombo(MealCombo combo) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: NutritionPalette.surfaceOf(context),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text(
          'Xóa combo',
          style: TextStyle(
            fontWeight: FontWeight.w800,
            color: NutritionPalette.textPrimaryOf(context),
          ),
        ),
        content: Text(
          'Xóa combo "${combo.name}"?',
          style: TextStyle(color: NutritionPalette.textSecondaryOf(context)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(
              'Hủy',
              style: TextStyle(color: NutritionPalette.textSecondaryOf(context)),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text(
              'Xóa',
              style: TextStyle(
                color: NutritionPalette.overLimit,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await widget.nutrition.deleteCombo(userId: combo.userId, comboId: combo.id);
  }

  Future<void> _openFoodDetail(FoodItem food) {
    return showNutritionFoodSheet(
      context,
      food: food,
      initialSlot: _slot,
      nutrition: widget.nutrition,
    );
  }

  List<Widget> _quickSection() {
    final n = widget.nutrition;
    final prev = n.previousDayMeal(_slot);
    final slotDone = n.todayEntries.any((e) => e.slot == _slot);
    final showPrev = prev.isNotEmpty && !slotDone;
    final combos = n.combos;
    final frequent = n.frequentFoods;
    if (!showPrev && combos.isEmpty && frequent.isEmpty) return const [];

    return [
      const SizedBox(height: 14),
      if (showPrev)
        _RepeatMealCard(
          title: '${_slot.label} ${n.isToday ? 'hôm qua' : 'ngày trước'}',
          description: prev.map((e) => e.foodName).join(' + '),
          calories: prev.fold<int>(0, (sum, e) => sum + e.calories),
          color: nutritionSlotColor(_slot),
          onRepeat: _repeatPrevious,
        ),
      if (combos.isNotEmpty) ...[
        const SizedBox(height: 12),
        const _QuickLabel(
          icon: Icons.bookmark_rounded,
          text: 'Combo của tôi · chạm để thêm, giữ để xóa',
        ),
        const SizedBox(height: 8),
        _HorizontalPillRow(
          height: 38,
          children: [
            for (final combo in combos)
              _QuickChip(
                label: combo.name,
                trailing: '${combo.calories} kcal',
                icon: Icons.bookmark_rounded,
                color: NutritionPalette.emeraldDeep,
                onTap: () => _addCombo(combo),
                onLongPress: () => _confirmDeleteCombo(combo),
              ),
          ],
        ),
      ],
      if (frequent.isNotEmpty) ...[
        const SizedBox(height: 12),
        const _QuickLabel(
          icon: Icons.history_rounded,
          text: 'Hay ăn',
        ),
        const SizedBox(height: 8),
        _HorizontalPillRow(
          height: 38,
          children: [
            for (final food in frequent)
              _QuickChip(
                label: food.name,
                trailing: '${food.calories} kcal',
                icon: Icons.add_rounded,
                color: NutritionPalette.calorieAccent,
                onTap: () => _addToCart(food),
              ),
          ],
        ),
      ],
    ];
  }

  List<Widget> _gramChildren() {
    final n = widget.nutrition;
    final groups = <String>[];
    for (final i in n.ingredients) {
      if (!groups.contains(i.group)) groups.add(i.group);
    }
    final items = n.searchIngredients(keyword: _query, group: _ingGroup);

    return [
      _HorizontalPillRow(
        children: [
          for (final slot in MealSlot.values)
            _FilterPill(
              label: slot.label,
              icon: nutritionSlotIcon(slot),
              selected: _slot == slot,
              color: nutritionSlotColor(slot),
              onTap: () => setState(() => _slot = slot),
            ),
        ],
      ),
      const SizedBox(height: 10),
      _HorizontalPillRow(
        children: [
          _FilterPill(
            label: 'Tất cả',
            selected: _ingGroup == null,
            color: NutritionPalette.emeraldDeep,
            onTap: () => setState(() => _ingGroup = null),
          ),
          for (final g in groups)
            _FilterPill(
              label: g,
              selected: _ingGroup == g,
              color: NutritionPalette.emeraldDeep,
              onTap: () => setState(() => _ingGroup = _ingGroup == g ? null : g),
            ),
        ],
      ),
      const SizedBox(height: 18),
      _MenuListHeader(
        icon: Icons.scale_rounded,
        title: 'Nguyên liệu · tính theo gram',
        count: items.length,
        color: NutritionPalette.emeraldDeep,
        tint: NutritionPalette.proteinTint,
      ),
      if (items.isEmpty)
        const _InfoBox(
          icon: Icons.search_off_rounded,
          text: 'Không tìm thấy nguyên liệu phù hợp.',
        ),
      for (final ing in items)
        IngredientTile(
          ingredient: ing,
          onTap: () => _openGramSheet(ing),
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);

    return ListenableBuilder(
      listenable: widget.nutrition,
      builder: (context, _) {
        final showVietnam =
            _source == _MenuSource.all || _source == _MenuSource.vietnam;
        final showHomemade = _source == _MenuSource.homemade;
        final showWorld = _source != _MenuSource.vietnam && !showHomemade;
        final homemade = showHomemade ? _homemadeFoods : const <FoodItem>[];
        final vietnamese = showVietnam ? _vietnamese : const <FoodItem>[];
        final world = showWorld ? _world : const <FoodItem>[];
        final groups = _groups;
        final hasCart = widget.nutrition.cartCount > 0;

        return Stack(
          children: [
            NutritionScrollTopWrapper(
              bottomOffset: hasCart ? 96 : 16,
              builder: (scrollController) {
                return ListView(
                  controller: scrollController,
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: EdgeInsets.fromLTRB(
                    16,
                    8,
                    16,
                    hasCart ? 116 : 28,
                  ),
                  children: [
                    SmartMealPlannerPromoCard(nutrition: widget.nutrition),
                    // Search bar + prominent AI Camera pill button
                    Row(
                      children: [
                        Expanded(
                          child: _SearchBar(
                            controller: _controller,
                            focusNode: _searchFocus,
                            focused: _searchFocused,
                            hint: _byGrams
                                ? 'Tìm nguyên liệu: cơm, ức gà, trứng...'
                                : 'Tìm món: phở, bún chả, salmon...',
                            onChanged: _onQueryChanged,
                            onClear: () {
                              _controller.clear();
                              _onQueryChanged('');
                            },
                          ),
                        ),
                        const SizedBox(width: 8),
                        _AiCameraIconButton(onTap: _searchByPhoto),
                      ],
                    ),
                    const SizedBox(height: 10),
                    // Sleek compact AI Food Recognition banner button
                    _AiPhotoBannerButton(onTap: _searchByPhoto),
                    const SizedBox(height: 12),
                    // Mode toggle
                    NutritionSegmentedControl(
                      labels: const ['Theo món ăn', 'Theo định lượng (g)'],
                      icons: const [
                        Icons.restaurant_menu_rounded,
                        Icons.scale_rounded,
                      ],
                      selectedIndex: _byGrams ? 1 : 0,
                      onChanged: (i) {
                        setState(() => _byGrams = i == 1);
                        _runUsda();
                      },
                    ),
                    const SizedBox(height: 14),
                    if (_byGrams)
                      ..._gramChildren()
                    else ...[
                      // Circular food categories
                      _CircularCategoryScroller(
                        selected: _source,
                        onSelect: (source) {
                          if (source == _MenuSource.all) {
                            _setSource(_MenuSource.all);
                          } else {
                            _setSource(
                              _source == source ? _MenuSource.all : source,
                            );
                          }
                        },
                      ),
                      const SizedBox(height: 10),
                      // Meal slot pills
                      _HorizontalPillRow(
                        children: [
                          for (final slot in MealSlot.values)
                            _FilterPill(
                              label: slot.label,
                              icon: nutritionSlotIcon(slot),
                              selected: _slot == slot,
                              color: nutritionSlotColor(slot),
                              onTap: () => setState(() => _slot = slot),
                            ),
                        ],
                      ),
                      if (_query.isEmpty) ..._quickSection(),
                      if (showVietnam && groups.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        _HorizontalPillRow(
                          children: [
                            _FilterPill(
                              label: 'Chay',
                              icon: Icons.eco_rounded,
                              selected: _vegetarian == true,
                              color: NutritionPalette.emeraldDeep,
                              onTap: () => setState(
                                () => _vegetarian =
                                    _vegetarian == true ? null : true,
                              ),
                            ),
                            _FilterPill(
                              label: 'Mặn',
                              icon: Icons.kebab_dining_rounded,
                              selected: _vegetarian == false,
                              color: NutritionPalette.calorieAccent,
                              onTap: () => setState(
                                () => _vegetarian =
                                    _vegetarian == false ? null : false,
                              ),
                            ),
                            for (final group in groups)
                              _FilterPill(
                                label: group.replaceFirst('Món ', ''),
                                selected: _group == group,
                                color: NutritionPalette.emeraldDeep,
                                onTap: () => setState(
                                  () => _group = _group == group ? null : group,
                                ),
                              ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 18),
                      if (showVietnam) ...[
                        _MenuListHeader(
                          icon: Icons.ramen_dining_rounded,
                          title: 'Món Việt',
                          count: vietnamese.length,
                          color: NutritionPalette.calorieAccent,
                          tint: NutritionPalette.calorieTint,
                        ),
                        if (vietnamese.isEmpty)
                          const _InfoBox(
                            icon: Icons.search_off_rounded,
                            text: 'Không tìm thấy món Việt phù hợp.',
                          ),
                        for (final food in vietnamese)
                          _FoodRow(
                            food: food,
                            inCart: widget.nutrition.cartPortionOf(food.id),
                            onTap: () => _openFoodDetail(food),
                            onAdd: () => _addToCart(food),
                          ),
                      ],
                      if (showHomemade) ...[
                        _MenuListHeader(
                          icon: Icons.soup_kitchen_rounded,
                          title: 'Món tự nấu',
                          count: homemade.length,
                          color: NutritionPalette.emeraldDeep,
                          tint: NutritionPalette.proteinTint,
                        ),
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: _CreateRecipeButton(
                            onTap: _openRecipeBuilder,
                          ),
                        ),
                        if (homemade.isEmpty)
                          const _InfoBox(
                            icon: Icons.soup_kitchen_rounded,
                            text:
                                'Chưa có món tự nấu. Bấm "Tạo món tự nấu mới" để gộp nguyên liệu theo gram thành một món.',
                          ),
                        for (final food in homemade)
                          _FoodRow(
                            food: food,
                            inCart: widget.nutrition.cartPortionOf(food.id),
                            onTap: () => _openFoodDetail(food),
                            onAdd: () => _addToCart(food),
                          ),
                      ],
                      if (showWorld) ...[
                        const SizedBox(height: 10),
                        _MenuListHeader(
                          icon: _source == _MenuSource.drink
                              ? Icons.local_cafe_rounded
                              : Icons.public_rounded,
                          title: _source == _MenuSource.drink
                              ? 'Đồ uống'
                              : 'Món Tây & nguyên liệu quốc tế',
                          count: _wantsUsda || world.isNotEmpty
                              ? world.length
                              : null,
                          color: NutritionPalette.carb,
                          tint: NutritionPalette.carbTint,
                          loading: _loading,
                        ),
                        if (_loading)
                          const Padding(
                            padding: EdgeInsets.only(bottom: 12),
                            child: NutritionSkeletonList(
                              count: 3,
                              itemHeight: 84,
                            ),
                          ),
                        if (_error != null)
                          _InfoBox(
                            icon: Icons.cloud_off_rounded,
                            text: _error!,
                            actionLabel: 'Thử lại',
                            onAction: _runUsda,
                          )
                        else if (_query.length < 2 &&
                            _source != _MenuSource.drink)
                          _WorldHint(
                            examples: _worldExamples,
                            missingProxy: !widget.nutrition.usdaConfigured,
                            onPick: (text) {
                              _controller.text = text;
                              _controller.selection =
                                  TextSelection.collapsed(offset: text.length);
                              _onQueryChanged(text);
                            },
                          ),
                        if (_source == _MenuSource.drink && world.isEmpty)
                          const _InfoBox(
                            icon: Icons.search_off_rounded,
                            text: 'Không tìm thấy đồ uống phù hợp.',
                          ),
                        if (_wantsUsda &&
                            !_loading &&
                            _error == null &&
                            world.isEmpty)
                          const _InfoBox(
                            icon: Icons.search_off_rounded,
                            text:
                                'Không có kết quả phù hợp. Thử tên món bằng tiếng Anh, ví dụ "chicken breast".',
                          ),
                        for (final food in world)
                          _FoodRow(
                            food: food,
                            inCart: widget.nutrition.cartPortionOf(food.id),
                            onTap: () => _openFoodDetail(food),
                            onAdd: () => _addToCart(food),
                          ),
                      ],
                    ],
                  ],
                );
              },
            ),
            if (hasCart)
              Positioned(
                left: 16,
                right: 16,
                bottom: 12,
                child: _NutritionCartBar(
                  count: widget.nutrition.cartCount,
                  calories: widget.nutrition.cartCalories,
                  slot: _slot,
                  onOpen: _openCart,
                  onCommit: () => _commitCart(_slot),
                ),
              ),
          ],
        );
      },
    );
  }
}

// ---------------------------------------------------------------------------
// Search Bar & AI Camera Buttons
// ---------------------------------------------------------------------------

class _SearchBar extends StatelessWidget {
  const _SearchBar({
    required this.controller,
    required this.focusNode,
    required this.focused,
    required this.hint,
    required this.onChanged,
    required this.onClear,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final bool focused;
  final String hint;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final disableAnim = MediaQuery.disableAnimationsOf(context);
    return AnimatedContainer(
      duration: disableAnim ? Duration.zero : const Duration(milliseconds: 180),
      curve: Curves.easeOutCubic,
      decoration: BoxDecoration(
        color: NutritionPalette.surfaceOf(context),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: focused
              ? NutritionPalette.emerald
              : NutritionPalette.cardBorderOf(context),
          width: focused ? 1.6 : 1,
        ),
        boxShadow: focused
            ? [
                BoxShadow(
                  color: NutritionPalette.emerald.withValues(alpha: 0.18),
                  blurRadius: 16,
                  offset: const Offset(0, 4),
                ),
              ]
            : NutritionPalette.cardShadowOf(context),
      ),
      child: TextField(
        controller: controller,
        focusNode: focusNode,
        onChanged: onChanged,
        textInputAction: TextInputAction.search,
        style: TextStyle(
          fontSize: 13.5,
          fontWeight: FontWeight.w500,
          color: NutritionPalette.textPrimaryOf(context),
        ),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: TextStyle(
            fontSize: 13,
            color: NutritionPalette.textSecondaryOf(context),
          ),
          prefixIcon: Icon(
            Icons.search_rounded,
            size: 21,
            color: focused
                ? NutritionPalette.emeraldDeep
                : NutritionPalette.textSecondaryOf(context),
          ),
          suffixIcon: controller.text.isEmpty
              ? null
              : IconButton(
                  tooltip: 'Xóa tìm kiếm',
                  onPressed: onClear,
                  icon: Icon(
                    Icons.close_rounded,
                    size: 19,
                    color: NutritionPalette.textSecondaryOf(context),
                  ),
                ),
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
          filled: false,
          isDense: true,
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 4, vertical: 14),
        ),
      ),
    );
  }
}

class _AiCameraIconButton extends StatelessWidget {
  const _AiCameraIconButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'Nhận diện món ăn',
      child: NutritionPressScale(
        borderRadius: BorderRadius.circular(18),
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: Container(
          height: 50,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                NutritionPalette.emeraldDeep,
                NutritionPalette.emerald,
                NutritionPalette.teal,
              ],
            ),
            borderRadius: BorderRadius.circular(18),
            boxShadow: const [
              BoxShadow(
                color: Color(0x33047857),
                blurRadius: 12,
                offset: Offset(0, 4),
              ),
            ],
          ),
          child: const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.photo_camera_rounded,
                size: 20,
                color: Colors.white,
              ),
              SizedBox(width: 5),
              Text(
                'AI',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                  letterSpacing: 0.3,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AiPhotoBannerButton extends StatelessWidget {
  const _AiPhotoBannerButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return NutritionPressScale(
      borderRadius: BorderRadius.circular(18),
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              NutritionPalette.mintSurfaceOf(context),
              NutritionPalette.emerald.withValues(alpha: 0.12),
            ],
          ),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: NutritionPalette.emerald.withValues(alpha: 0.35),
            width: 1.1,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    NutritionPalette.emeraldDeep,
                    NutritionPalette.teal,
                  ],
                ),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(
                Icons.add_a_photo_rounded,
                color: Colors.white,
                size: 18,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          'Nhận diện món ăn',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                            color: NutritionPalette.textPrimaryOf(context),
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 1.5,
                        ),
                        decoration: BoxDecoration(
                          color: NutritionPalette.emeraldDeep,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Text(
                          'Món ăn từ ảnh',
                          style: TextStyle(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 1),
                  Text(
                    'Chụp hoặc chọn ảnh để AI ước tính món & calo',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.5,
                      color: NutritionPalette.textSecondaryOf(context),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 4),
            const Icon(
              Icons.chevron_right_rounded,
              color: NutritionPalette.emeraldDeep,
              size: 20,
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Circular Food Categories
// ---------------------------------------------------------------------------

class _CircularCategoryScroller extends StatelessWidget {
  const _CircularCategoryScroller({
    required this.selected,
    required this.onSelect,
  });

  final _MenuSource selected;
  final ValueChanged<_MenuSource> onSelect;

  @override
  Widget build(BuildContext context) {
    const items = [
      (
        source: _MenuSource.all,
        label: 'Tất cả',
        asset: 'assets/images/food/food_default.jpg',
        icon: Icons.apps_rounded,
      ),
      (
        source: _MenuSource.vietnam,
        label: 'Món Việt',
        asset: 'assets/images/food/food_mon_nuoc.jpg',
        icon: Icons.ramen_dining_rounded,
      ),
      (
        source: _MenuSource.world,
        label: 'Món Tây',
        asset: 'assets/images/food/food_tay.jpg',
        icon: Icons.public_rounded,
      ),
      (
        source: _MenuSource.drink,
        label: 'Đồ uống',
        asset: 'assets/images/food/food_drink.jpg',
        icon: Icons.local_cafe_rounded,
      ),
      (
        source: _MenuSource.homemade,
        label: 'Tự nấu',
        asset: 'assets/images/food/food_canh_lau.jpg',
        icon: Icons.soup_kitchen_rounded,
      ),
    ];

    return SizedBox(
      height: 102,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
        itemCount: items.length,
        separatorBuilder: (_, _) => const SizedBox(width: 12),
        itemBuilder: (context, index) {
          final item = items[index];
          return _CircularCategoryButton(
            label: item.label,
            assetPath: item.asset,
            fallbackIcon: item.icon,
            selected: selected == item.source,
            onTap: () {
              HapticFeedback.selectionClick();
              onSelect(item.source);
            },
          );
        },
      ),
    );
  }
}

class _CircularCategoryButton extends StatelessWidget {
  const _CircularCategoryButton({
    required this.label,
    required this.assetPath,
    required this.fallbackIcon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final String assetPath;
  final IconData fallbackIcon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final disableAnim = MediaQuery.disableAnimationsOf(context);
    return NutritionPressScale(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: SizedBox(
        width: 66,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedContainer(
              duration: disableAnim
                  ? Duration.zero
                  : const Duration(milliseconds: 180),
              curve: Curves.easeOutCubic,
              width: 56,
              height: 56,
              padding: EdgeInsets.all(selected ? 2.5 : 1.5),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: NutritionPalette.surfaceOf(context),
                border: Border.all(
                  color: selected
                      ? NutritionPalette.emerald
                      : NutritionPalette.cardBorderOf(context),
                  width: selected ? 2.2 : 1,
                ),
                boxShadow: selected
                    ? [
                        BoxShadow(
                          color:
                              NutritionPalette.emerald.withValues(alpha: 0.28),
                          blurRadius: 12,
                          offset: const Offset(0, 4),
                        ),
                      ]
                    : const [
                        BoxShadow(
                          color: Color(0x0A0F241D),
                          blurRadius: 8,
                          offset: Offset(0, 3),
                        ),
                      ],
              ),
              child: ClipOval(
                child: Image.asset(
                  assetPath,
                  fit: BoxFit.cover,
                  cacheWidth: 180,
                  errorBuilder: (_, _, _) => Container(
                    color: selected
                        ? NutritionPalette.mintSurfaceOf(context)
                        : NutritionPalette.backgroundOf(context),
                    alignment: Alignment.center,
                    child: Icon(
                      fallbackIcon,
                      size: 24,
                      color: selected
                          ? NutritionPalette.emeraldDeep
                          : NutritionPalette.textSecondaryOf(context),
                    ),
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
                fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                color: selected
                    ? NutritionPalette.emeraldDeep
                    : NutritionPalette.textSecondaryOf(context),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Horizontal Filter Pills & Section Header
// ---------------------------------------------------------------------------

class _HorizontalPillRow extends StatelessWidget {
  const _HorizontalPillRow({
    required this.children,
    this.height = 36,
  });

  final List<Widget> children;
  final double height;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        itemCount: children.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (_, i) => children[i],
      ),
    );
  }
}

class _FilterPill extends StatelessWidget {
  const _FilterPill({
    required this.label,
    required this.selected,
    required this.color,
    required this.onTap,
    this.icon,
  });

  final String label;
  final IconData? icon;
  final bool selected;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final disableAnim = MediaQuery.disableAnimationsOf(context);
    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      child: AnimatedContainer(
        duration:
            disableAnim ? Duration.zero : const Duration(milliseconds: 180),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(horizontal: 13),
        decoration: BoxDecoration(
          color: selected
              ? Color.alphaBlend(
                  color.withValues(alpha: 0.14),
                  NutritionPalette.surfaceOf(context),
                )
              : NutritionPalette.surfaceOf(context),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: selected ? color : NutritionPalette.cardBorderOf(context),
            width: selected ? 1.4 : 1,
          ),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: color.withValues(alpha: 0.14),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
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
                size: 15,
                color: selected ? color : NutritionPalette.textSecondaryOf(context),
              ),
              const SizedBox(width: 5),
            ],
            Text(
              label,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: selected ? color : NutritionPalette.textSecondaryOf(context),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MenuListHeader extends StatelessWidget {
  const _MenuListHeader({
    required this.icon,
    required this.title,
    required this.color,
    required this.tint,
    this.count,
    this.loading = false,
  });

  final IconData icon;
  final String title;
  final Color color;
  final Color tint;
  final int? count;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 2, bottom: 10),
      child: Row(
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: tint,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 17, color: color),
          ),
          const SizedBox(width: 10),
          Flexible(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 15.5,
                fontWeight: FontWeight.w800,
                color: NutritionPalette.textPrimaryOf(context),
                letterSpacing: -0.2,
              ),
            ),
          ),
          if (count != null) ...[
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(
                color: NutritionPalette.mintSurfaceOf(context),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: NutritionPalette.cardBorderOf(context)),
              ),
              child: Text(
                '$count',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: NutritionPalette.textSecondaryOf(context),
                ),
              ),
            ),
          ],
          const Spacer(),
          if (loading)
            const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: NutritionPalette.emeraldDeep,
              ),
            ),
        ],
      ),
    );
  }
}

class _CreateRecipeButton extends StatelessWidget {
  const _CreateRecipeButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return NutritionPressScale(
      borderRadius: BorderRadius.circular(18),
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      child: Container(
        height: 46,
        decoration: BoxDecoration(
          gradient: NutritionPalette.emeraldButtonGradient,
          borderRadius: BorderRadius.circular(18),
          boxShadow: NutritionPalette.glassShadowOf(context),
        ),
        child: const Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.add_rounded, color: Colors.white, size: 20),
            SizedBox(width: 6),
            Text(
              'Tạo món tự nấu mới',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Info Box & USDA World Hint
// ---------------------------------------------------------------------------

class _InfoBox extends StatelessWidget {
  const _InfoBox({
    required this.icon,
    required this.text,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String text;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return NutritionWhiteCard(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      radius: 18,
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: NutritionPalette.mintSurfaceOf(context),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: NutritionPalette.textSecondaryOf(context), size: 19),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 12.5,
                height: 1.35,
                color: NutritionPalette.textSecondaryOf(context),
              ),
            ),
          ),
          if (actionLabel != null && onAction != null)
            TextButton(
              onPressed: onAction,
              style: TextButton.styleFrom(
                foregroundColor: NutritionPalette.emeraldDeep,
                textStyle: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              child: Text(actionLabel!),
            ),
        ],
      ),
    );
  }
}

class _WorldHint extends StatelessWidget {
  const _WorldHint({
    required this.examples,
    required this.missingProxy,
    required this.onPick,
  });

  final List<String> examples;
  final bool missingProxy;
  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: NutritionPalette.carbTint,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: NutritionPalette.carb.withValues(alpha: 0.2),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Gõ tên món tiếng Anh để tra cứu món quốc tế (giá trị trên 100g).',
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: NutritionPalette.textPrimaryOf(context),
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final e in examples)
                NutritionPressScale(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () => onPick(e),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 11,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: NutritionPalette.surfaceOf(context),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: NutritionPalette.carb.withValues(alpha: 0.24),
                      ),
                    ),
                    child: Text(
                      e,
                      style: const TextStyle(
                        fontSize: 12,
                        color: NutritionPalette.carb,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          if (missingProxy) ...[
            const SizedBox(height: 10),
            Text(
              'Chưa kết nối máy chủ tra cứu quốc tế. Bạn vẫn có thể tìm món Việt.',
              style: TextStyle(
                fontSize: 11.5,
                color: NutritionPalette.textSecondaryOf(context),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Quick Section: Repeat Meal, Combos, Frequent Foods
// ---------------------------------------------------------------------------

class _QuickLabel extends StatelessWidget {
  const _QuickLabel({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 15, color: NutritionPalette.textSecondaryOf(context)),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: NutritionPalette.textSecondaryOf(context),
            ),
          ),
        ),
      ],
    );
  }
}

class _QuickChip extends StatelessWidget {
  const _QuickChip({
    required this.label,
    required this.trailing,
    required this.icon,
    required this.color,
    required this.onTap,
    this.onLongPress,
  });

  final String label;
  final String trailing;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    return NutritionPressScale(
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      onLongPress: onLongPress,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: NutritionPalette.surfaceOf(context),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: NutritionPalette.cardBorderOf(context)),
          boxShadow: const [
            BoxShadow(
              color: Color(0x080F241D),
              blurRadius: 6,
              offset: Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 15, color: color),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: NutritionPalette.textPrimaryOf(context),
              ),
            ),
            const SizedBox(width: 6),
            Text(
              trailing,
              style: TextStyle(
                fontSize: 11,
                color: NutritionPalette.textSecondaryOf(context),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RepeatMealCard extends StatelessWidget {
  const _RepeatMealCard({
    required this.title,
    required this.description,
    required this.calories,
    required this.color,
    required this.onRepeat,
  });

  final String title;
  final String description;
  final int calories;
  final Color color;
  final VoidCallback onRepeat;

  @override
  Widget build(BuildContext context) {
    return NutritionWhiteCard(
      padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
      radius: 18,
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(Icons.history_rounded, color: color, size: 21),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$title · $calories kcal',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: NutritionPalette.textPrimaryOf(context),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  description,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    color: NutritionPalette.textSecondaryOf(context),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          FilledButton(
            onPressed: () {
              HapticFeedback.selectionClick();
              onRepeat();
            },
            style: FilledButton.styleFrom(
              backgroundColor: color,
              foregroundColor: Colors.white,
              visualDensity: VisualDensity.compact,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              textStyle: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
              ),
            ),
            child: const Text('Ăn lại'),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Food Row Card
// ---------------------------------------------------------------------------

class _FoodRow extends StatelessWidget {
  const _FoodRow({
    required this.food,
    required this.onTap,
    required this.onAdd,
    this.inCart = 0,
  });

  final FoodItem food;
  final VoidCallback onTap;
  final VoidCallback onAdd;
  final double inCart;

  @override
  Widget build(BuildContext context) {
    final extra = food is CatalogFood ? food as CatalogFood : null;
    final veg = extra != null && extra.vegetarian;
    final usda = isUsdaFood(food);

    return NutritionWhiteCard(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(11),
      radius: 20,
      onTap: onTap,
      borderColor: inCart > 0
          ? NutritionPalette.emerald.withValues(alpha: 0.45)
          : NutritionPalette.cardBorderOf(context),
      child: Row(
        children: [
          FoodThumb(
            food: food,
            size: 60,
            radius: 16,
            background: nutritionFoodTint(food),
            fallback: Icon(
              nutritionFoodIcon(food),
              color: nutritionFoodColor(food),
              size: 28,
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
                    color: NutritionPalette.textPrimaryOf(context),
                    height: 1.25,
                  ),
                ),
                const SizedBox(height: 3),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      '${food.calories} kcal · ${food.servingLabel}',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w500,
                        color: NutritionPalette.textSecondaryOf(context),
                      ),
                    ),
                    if (veg)
                      const _MiniBadge(
                        label: 'Chay',
                        icon: Icons.eco_rounded,
                        color: NutritionPalette.emeraldDeep,
                        background: NutritionPalette.proteinTint,
                      ),
                    if (usda)
                      const _MiniBadge(
                        label: 'Quốc tế',
                        icon: Icons.public_rounded,
                        color: NutritionPalette.carb,
                        background: NutritionPalette.carbTint,
                      ),
                  ],
                ),
                const SizedBox(height: 7),
                Wrap(
                  spacing: 5,
                  runSpacing: 4,
                  children: [
                    NutritionMacroChip(
                      label: 'P',
                      value: '${formatGrams(food.protein.toDouble())}g',
                      color: NutritionPalette.protein,
                    ),
                    NutritionMacroChip(
                      label: 'C',
                      value: '${formatGrams(food.carbs.toDouble())}g',
                      color: NutritionPalette.carb,
                    ),
                    NutritionMacroChip(
                      label: 'F',
                      value: '${formatGrams(food.fat.toDouble())}g',
                      color: NutritionPalette.fat,
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          NutritionPressScale(
            onTap: onAdd,
            borderRadius: BorderRadius.circular(20),
            child: AnimatedContainer(
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 180),
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: inCart > 0
                    ? NutritionPalette.emeraldButtonGradient
                    : null,
                color: inCart > 0 ? null : NutritionPalette.mintSurfaceOf(context),
                border: Border.all(
                  color: inCart > 0
                      ? Colors.transparent
                      : NutritionPalette.emerald.withValues(alpha: 0.35),
                ),
              ),
              alignment: Alignment.center,
              child: inCart > 0
                  ? Text(
                      formatPortionNumber(inCart),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                      ),
                    )
                  : const Icon(
                      Icons.add_rounded,
                      color: NutritionPalette.emeraldDeep,
                      size: 22,
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniBadge extends StatelessWidget {
  const _MiniBadge({
    required this.label,
    required this.icon,
    required this.color,
    required this.background,
  });

  final String label;
  final IconData icon;
  final Color color;
  final Color background;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 11, color: color),
          const SizedBox(width: 3),
          Text(
            label,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Floating Emerald Glass CartBar & CartSheet
// ---------------------------------------------------------------------------

class _NutritionCartBar extends StatelessWidget {
  const _NutritionCartBar({
    required this.count,
    required this.calories,
    required this.slot,
    required this.onOpen,
    required this.onCommit,
  });

  final int count;
  final int calories;
  final MealSlot slot;
  final VoidCallback onOpen;
  final VoidCallback onCommit;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(22),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
        child: Container(
          padding: const EdgeInsets.fromLTRB(10, 8, 8, 8),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                NutritionPalette.emeraldDeep.withValues(alpha: 0.92),
                NutritionPalette.teal.withValues(alpha: 0.88),
              ],
            ),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.25),
              width: 1.1,
            ),
            boxShadow: const [
              BoxShadow(
                color: Color(0x33047857),
                blurRadius: 20,
                offset: Offset(0, 8),
              ),
            ],
          ),
          child: Row(
            children: [
              Expanded(
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: onOpen,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 4,
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.18),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Icon(
                              Icons.shopping_basket_rounded,
                              color: Colors.white,
                              size: 20,
                            ),
                          ),
                          const SizedBox(width: 9),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  '$count món · $calories kcal',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const Text(
                                  'Chạm để xem giỏ',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: Colors.white70,
                                    fontSize: 11,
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
              ),
              const SizedBox(width: 8),
              Flexible(
                flex: 0,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 164),
                  child: FilledButton(
                    onPressed: onCommit,
                    style: FilledButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: NutritionPalette.emeraldDeep,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                      textStyle: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    child: Text(
                      'Thêm vào ${slot.label.toLowerCase()}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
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

class _NutritionCartSheet extends StatefulWidget {
  const _NutritionCartSheet({
    required this.nutrition,
    required this.initialSlot,
  });

  final NutritionRepository nutrition;
  final MealSlot initialSlot;

  @override
  State<_NutritionCartSheet> createState() => _NutritionCartSheetState();
}

class _NutritionCartSheetState extends State<_NutritionCartSheet> {
  late MealSlot _slot = widget.initialSlot;

  Future<void> _saveCombo() async {
    final user = AuthScope.of(context, listen: false).currentUser;
    final items = widget.nutrition.cart;
    if (user == null || items.isEmpty) return;
    final messenger = ScaffoldMessenger.of(context);
    final name = await showDialog<String>(
      context: context,
      builder: (_) => _ComboNameDialog(initial: _slot.label),
    );
    if (name == null) return;
    await widget.nutrition.saveCombo(
      userId: user.id,
      name: name,
      items: items,
    );
    _showMenuToast(
      messenger,
      'Đã lưu combo "${name.isEmpty ? 'Combo của tôi' : name}".',
    );
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);

    return ListenableBuilder(
      listenable: widget.nutrition,
      builder: (context, _) {
        final cart = widget.nutrition.cart;
        return Container(
          constraints: BoxConstraints(maxHeight: media.size.height * 0.82),
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
          decoration: BoxDecoration(
            color: NutritionPalette.backgroundOf(context),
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
                      color:
                          NutritionPalette.textSecondaryOf(context).withValues(alpha: 0.25),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Giỏ món (${cart.length})',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: NutritionPalette.textPrimaryOf(context),
                        ),
                      ),
                    ),
                    if (cart.isNotEmpty)
                      TextButton(
                        onPressed: widget.nutrition.clearCart,
                        style: TextButton.styleFrom(
                          foregroundColor: NutritionPalette.overLimit,
                          textStyle: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        child: const Text('Xóa hết'),
                      ),
                  ],
                ),
                if (cart.isEmpty)
                  Padding(
                    padding: EdgeInsets.symmetric(vertical: 28),
                    child: Center(
                      child: Text(
                        'Giỏ đang trống. Bấm + cạnh món để thêm.',
                        style: TextStyle(
                          fontSize: 13,
                          color: NutritionPalette.textSecondaryOf(context),
                        ),
                      ),
                    ),
                  ),
                Flexible(
                  child: ListView(
                    shrinkWrap: true,
                    children: [
                      for (final item in cart)
                        NutritionWhiteCard(
                          margin: const EdgeInsets.only(bottom: 8),
                          padding: const EdgeInsets.fromLTRB(12, 8, 6, 8),
                          radius: 16,
                          child: Row(
                            children: [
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
                                        color: NutritionPalette.textPrimaryOf(context),
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      '${item.calories} kcal · ${isIngredientFoodId(item.food.id) ? '${gramsOfPortion(item.portion)}g' : formatPortionText(item.portion)}',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: NutritionPalette.textSecondaryOf(context),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                onPressed: () =>
                                    widget.nutrition.setCartPortion(
                                  item.food.id,
                                  item.portion - 0.5,
                                ),
                                icon: Icon(
                                  item.portion <= 0.5
                                      ? Icons.delete_outline_rounded
                                      : Icons.remove_circle_outline_rounded,
                                  color: item.portion <= 0.5
                                      ? NutritionPalette.overLimit
                                      : NutritionPalette.textSecondaryOf(context),
                                ),
                              ),
                              IconButton(
                                onPressed: () =>
                                    widget.nutrition.setCartPortion(
                                  item.food.id,
                                  item.portion + 0.5,
                                ),
                                icon: const Icon(
                                  Icons.add_circle_outline_rounded,
                                  color: NutritionPalette.emeraldDeep,
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                _HorizontalPillRow(
                  children: [
                    for (final slot in MealSlot.values)
                      _FilterPill(
                        label: slot.label,
                        icon: nutritionSlotIcon(slot),
                        selected: _slot == slot,
                        color: nutritionSlotColor(slot),
                        onTap: () => setState(() => _slot = slot),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    OutlinedButton.icon(
                      onPressed: cart.isEmpty ? null : _saveCombo,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: NutritionPalette.emeraldDeep,
                        side: const BorderSide(
                          color: NutritionPalette.emerald,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 11,
                        ),
                      ),
                      icon: const Icon(Icons.bookmark_add_outlined, size: 18),
                      label: const Text(
                        'Lưu combo',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: SizedBox(
                        height: 44,
                        child: FilledButton(
                          onPressed: cart.isEmpty
                              ? null
                              : () => Navigator.of(context).pop(_slot),
                          style: FilledButton.styleFrom(
                            backgroundColor: NutritionPalette.emeraldDeep,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                            textStyle: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          child: Text(
                            'Thêm tất cả vào ${_slot.label.toLowerCase()}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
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
}

class _ComboNameDialog extends StatefulWidget {
  const _ComboNameDialog({required this.initial});

  final String initial;

  @override
  State<_ComboNameDialog> createState() => _ComboNameDialogState();
}

class _ComboNameDialogState extends State<_ComboNameDialog> {
  late final _controller = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: NutritionPalette.surfaceOf(context),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      title: Text(
        'Lưu thành combo',
        style: TextStyle(
          fontWeight: FontWeight.w800,
          color: NutritionPalette.textPrimaryOf(context),
        ),
      ),
      content: TextField(
        controller: _controller,
        autofocus: true,
        maxLength: 30,
        textCapitalization: TextCapitalization.sentences,
        decoration: const InputDecoration(
          hintText: 'Ví dụ: Bữa sáng quen thuộc',
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(
            'Hủy',
            style: TextStyle(color: NutritionPalette.textSecondaryOf(context)),
          ),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(_controller.text.trim()),
          child: const Text(
            'Lưu',
            style: TextStyle(
              color: NutritionPalette.emeraldDeep,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }
}

void _showMenuToast(ScaffoldMessengerState messenger, String text) {
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: NutritionPalette.textPrimary,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        content: Text(
          text,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
}
