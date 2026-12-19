import 'package:flutter/material.dart';

import '../../../data/app_scope.dart';
import '../../../data/auth_scope.dart';
import '../../../services/cross_module_intelligence.dart';
import '../../../theme/app_theme.dart';
import '../models/meal_planner_constants.dart';
import '../models/meal_planner_profile.dart';
import '../services/smart_meal_planner_engine.dart';
import '../services/smart_recipe_source.dart';
import '../widgets/appliance_grid_card.dart';
import 'meal_plan_result_screen.dart';

/// Màn hình khảo sát tương tác 8 bước giúp cá nhân hóa thực đơn thông minh
/// và danh sách đi chợ theo gia đình, thiết bị bếp, chế độ ăn và ngân sách.
class MealPlannerWizardScreen extends StatefulWidget {
  const MealPlannerWizardScreen({
    super.key,
    this.initialProfile,
    this.initialStep = 0,
    this.suggestedPantry = const {},
    this.sourceDish,
  });

  final MealPlannerProfile? initialProfile;
  final int initialStep;
  final Set<String> suggestedPantry;
  final String? sourceDish;

  @override
  State<MealPlannerWizardScreen> createState() =>
      _MealPlannerWizardScreenState();
}

class _MealPlannerWizardScreenState extends State<MealPlannerWizardScreen> {
  static const _titles = [
    'Bạn nấu cho ai?',
    'Nấu vào lúc nào?',
    'Bạn thích bữa ăn nào?',
    'Chế độ ăn của bạn?',
    'Bếp có thiết bị gì?',
    'Cần tránh món nào?',
    'Tủ lạnh có gì?',
    'Ngân sách đi chợ?',
  ];
  static const _totalSteps = 8;
  static const _icons = [
    Icons.people_alt_rounded,
    Icons.calendar_month_rounded,
    Icons.restaurant_rounded,
    Icons.spa_rounded,
    Icons.kitchen_rounded,
    Icons.shield_outlined,
    Icons.inventory_2_outlined,
    Icons.wallet_rounded,
  ];

  static const List<String> _canonicalMealOrder = [
    'breakfast',
    'lunch',
    'dinner',
    'snack',
  ];

  late int _currentStep;
  final TextEditingController _dislikeSearchController =
      TextEditingController();
  final TextEditingController _pantrySearchController = TextEditingController();

  bool _didInitDependencies = false;
  bool _isGenerating = false;
  Set<String> _shoppingChannels = {'traditional_market'};
  int _adults = 1;
  int _children = 0;
  Set<String> _selectedMeals = {'breakfast', 'lunch', 'dinner'};
  Set<int> _selectedDays = {1, 2, 3, 4, 5, 6, 7};
  Set<String> _appliances = {'stove', 'rice_cooker'};
  String _diet = 'none';
  Set<String> _vibes = {'family', 'quick_easy'};
  bool _hasCalorieGoal = false;
  int _dailyCalorieTarget = 2000;
  Set<String> _allergens = {};
  Set<String> _dislikedIngredients = {};
  Set<String> _pantryIngredients = {};
  int _budgetVnd = 350000;

  String _dislikeQuery = '';
  String _pantryQuery = '';

  @override
  void initState() {
    super.initState();
    _currentStep = widget.initialStep.clamp(0, _totalSteps - 1);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_didInitDependencies) return;
    _didInitDependencies = true;

    final user = context
        .getInheritedWidgetOfExactType<AuthScope>()
        ?.notifier
        ?.currentUser;
    final nutrition = context
        .getInheritedWidgetOfExactType<AppScope>()
        ?.notifier
        ?.nutrition;

    final startingProfile =
        widget.initialProfile ??
        nutrition?.loadMealPlannerProfile(userId: user?.id);

    if (startingProfile != null) {
      _shoppingChannels = startingProfile.shoppingChannels.isNotEmpty
          ? startingProfile.shoppingChannels.toSet()
          : {'traditional_market'};
      _adults = startingProfile.adults.clamp(1, 12);
      _children = startingProfile.children.clamp(0, 12);
      _selectedMeals = startingProfile.selectedMeals.isNotEmpty
          ? startingProfile.selectedMeals.toSet()
          : {'breakfast', 'lunch', 'dinner'};
      final validDays = startingProfile.selectedDays
          .where((d) => d >= 1 && d <= 7)
          .toSet();
      _selectedDays = validDays.isNotEmpty ? validDays : {1, 2, 3, 4, 5, 6, 7};
      _appliances = startingProfile.appliances.isNotEmpty
          ? startingProfile.appliances.toSet()
          : {'no_cook'};
      _diet = kDietOptions.any((d) => d.id == startingProfile.diet)
          ? startingProfile.diet
          : 'none';
      _vibes = startingProfile.vibes.toSet();
      _hasCalorieGoal = startingProfile.hasCalorieGoal;
      _dailyCalorieTarget = startingProfile.dailyCalorieTarget.clamp(
        1200,
        3500,
      );
      _allergens = startingProfile.allergens.toSet();
      _dislikedIngredients = startingProfile.dislikedIngredients.toSet();
      _pantryIngredients = startingProfile.pantryIngredients.toSet();
      _budgetVnd = startingProfile.budgetVnd.clamp(30000, 2500000);
    } else {
      _dailyCalorieTarget = (user?.dailyCalorieGoal ?? 2000).clamp(1200, 3500);
    }
  }

  @override
  void dispose() {
    _dislikeSearchController.dispose();
    _pantrySearchController.dispose();
    super.dispose();
  }

  MealPlannerProfile _buildProfile({String? userId}) {
    final orderedChannels = [
      for (final option in kShoppingChannelOptions)
        if (_shoppingChannels.contains(option.id)) option.id,
    ];
    final orderedMeals = [
      for (final meal in _canonicalMealOrder)
        if (_selectedMeals.contains(meal)) meal,
    ];
    final orderedDays = _selectedDays.toList()..sort();
    final orderedAppliances = [
      for (final option in kApplianceOptions)
        if (_appliances.contains(option.id)) option.id,
    ];
    final orderedVibes = [
      for (final option in kVibeOptions)
        if (_vibes.contains(option.id)) option.id,
    ];
    final orderedAllergens = [
      for (final option in kAllergenOptions)
        if (_allergens.contains(option.id)) option.id,
    ];
    final orderedDislikes = [
      for (final option in kDislikeIngredientOptions)
        if (_dislikedIngredients.contains(option.id)) option.id,
    ];
    final orderedPantry = [
      for (final option in kPantryIngredientOptions)
        if (_pantryIngredients.contains(option.id)) option.id,
    ];

    return MealPlannerProfile(
      shoppingChannels: orderedChannels.isEmpty
          ? const ['traditional_market']
          : orderedChannels,
      adults: _adults,
      children: _children,
      selectedMeals: orderedMeals.isEmpty
          ? const ['breakfast', 'lunch', 'dinner']
          : orderedMeals,
      selectedDays: orderedDays.isEmpty
          ? const [1, 2, 3, 4, 5, 6, 7]
          : orderedDays,
      appliances: orderedAppliances.isEmpty
          ? const ['no_cook']
          : orderedAppliances,
      diet: _diet,
      vibes: orderedVibes,
      hasCalorieGoal: _hasCalorieGoal,
      dailyCalorieTarget: _dailyCalorieTarget,
      allergens: orderedAllergens,
      dislikedIngredients: orderedDislikes,
      pantryIngredients: orderedPantry,
      budgetVnd: _budgetVnd,
      userId: userId,
    );
  }

  void _showNotice(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(message), duration: const Duration(seconds: 3)),
      );
  }

  String? _validateStep(int stepIndex) {
    switch (stepIndex) {
      case 0:
        if (_shoppingChannels.isEmpty) {
          return 'Vui lòng chọn ít nhất 1 kênh mua sắm.';
        }
        return null;
      case 1:
        if (_selectedMeals.isEmpty) {
          return 'Vui lòng chọn ít nhất 1 bữa ăn muốn gợi ý.';
        }

        if (_selectedDays.isEmpty) {
          return 'Vui lòng chọn ít nhất 1 ngày nấu ăn trong tuần.';
        }
        return null;
      case 4:
        if (_appliances.isEmpty) {
          return 'Hãy giữ ít nhất 1 lựa chọn (hoặc chọn "Không cần nấu").';
        }
        return null;
      default:
        return null;
    }
  }

  final _stepKeys = List.generate(_totalSteps, (_) => GlobalKey());

  void _goToStep(int step) {
    final anchor = _stepKeys[step].currentContext;
    if (anchor != null) {
      Scrollable.ensureVisible(anchor, alignment: .5);
    }
    FocusScope.of(context).unfocus();
    setState(() => _currentStep = step);
  }

  void _handleNext() {
    final error = _validateStep(_currentStep);
    if (error != null) {
      _showNotice(error);
      return;
    }
    if (_currentStep < _totalSteps - 1) {
      _goToStep(_currentStep + 1);
    }
  }

  void _handleBack() {
    if (_currentStep > 0) {
      _goToStep(_currentStep - 1);
    }
  }

  Future<void> _submitWizard() async {
    if (_isGenerating) return;
    for (var i = 0; i < _totalSteps; i++) {
      final error = _validateStep(i);
      if (error != null) {
        _goToStep(i);
        _showNotice(error);
        return;
      }
    }

    setState(() => _isGenerating = true);
    try {
      final user = context
          .getInheritedWidgetOfExactType<AuthScope>()
          ?.notifier
          ?.currentUser;
      final appData =
          context.getInheritedWidgetOfExactType<AppScope>()?.notifier;
      final nutrition = appData?.nutrition;
      final profile = _buildProfile(userId: user?.id);
      final holistic = appData == null
          ? null
          : CrossModuleIntelligenceEngine.fromScope(
              user: user,
              appData: appData,
            );

      final recipes = await SmartRecipeSource.instance.load();
      await nutrition?.saveMealPlannerProfile(profile, userId: user?.id);
      await nutrition?.saveMealPlannerGroceryChecked(
        <String>{},
        userId: user?.id,
      );
      final plan = SmartMealPlannerEngine.generate(
        catalog: recipes,
        profile: profile,
        holistic: holistic,
      );

      if (!mounted) return;
      await Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) =>
              MealPlanResultScreen(initialPlan: plan, initialProfile: profile),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _isGenerating = false);
      _showNotice('Không thể tạo thực đơn lúc này: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final last = _currentStep == _totalSteps - 1;
    return Scaffold(
      appBar: AppBar(
        title: Text('Bước ${_currentStep + 1} / $_totalSteps'),
        centerTitle: true,
      ),
      body: SafeArea(
        child: AbsorbPointer(
          absorbing: _isGenerating,
          child: Column(
            children: [
              LinearProgressIndicator(value: (_currentStep + 1) / _totalSteps),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (var i = 0; i < _totalSteps; i++)
                      KeyedSubtree(
                        key: _stepKeys[i],
                        child: IconButton(
                          key: ValueKey('wizard_step_pill_$i'),
                          tooltip: _titles[i],
                          style: IconButton.styleFrom(
                            backgroundColor: i == _currentStep
                                ? AppTheme.primaryDark
                                : null,
                            foregroundColor: i == _currentStep
                                ? Colors.white
                                : null,
                          ),
                          onPressed: () => _goToStep(i),
                          icon: Icon(_icons[i]),
                        ),
                      ),
                  ],
                ),
              ),
              Expanded(
                child: AnimatedSwitcher(
                  duration: MediaQuery.disableAnimationsOf(context)
                      ? Duration.zero
                      : const Duration(milliseconds: 180),
                  child: SingleChildScrollView(
                    key: ValueKey(_currentStep),
                    padding: const EdgeInsets.fromLTRB(18, 16, 18, 24),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 720),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            _titles[_currentStep],
                            style: Theme.of(context).textTheme.headlineSmall
                                ?.copyWith(fontWeight: FontWeight.w800),
                          ),
                          const SizedBox(height: 18),
                          ..._content(),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 8,
                ),
                child: Row(
                  children: [
                    if (_currentStep > 0) ...[
                      IconButton.outlined(
                        tooltip: 'Bước trước',
                        onPressed: _handleBack,
                        icon: const Icon(Icons.arrow_back_rounded),
                      ),
                      const SizedBox(width: 12),
                    ],
                    Expanded(
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: AppTheme.primaryDark,
                          minimumSize: const Size(48, 50),
                        ),
                        onPressed: last ? _submitWizard : _handleNext,
                        icon: Icon(
                          last
                              ? Icons.auto_awesome
                              : Icons.arrow_forward_rounded,
                        ),
                        label: Text(
                          _isGenerating
                              ? 'Đang tạo…'
                              : last
                              ? 'Tạo thực đơn'
                              : 'Tiếp theo',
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

  Widget _heading(String title) => Padding(
    padding: const EdgeInsets.only(top: 18, bottom: 10),
    child: Text(
      title,
      style: Theme.of(context).textTheme.titleMedium
          ?.copyWith(fontWeight: FontWeight.bold),
    ),
  );

  Widget _counter(
    String label,
    IconData icon,
    int value,
    int min,
    ValueChanged<int> update,
  ) => Card(
    child: Padding(
      padding: const EdgeInsets.all(8),
      child: Row(
        children: [
          Icon(icon, color: AppTheme.primary, size: 30),
          const SizedBox(width: 8),
          Expanded(child: Text(label)),
          IconButton(
            tooltip: 'Giảm $label',
            onPressed: value > min
                ? () => setState(() => update(value - 1))
                : null,
            icon: const Icon(Icons.remove_circle_outline),
          ),
          Text('$value', style: Theme.of(context).textTheme.titleLarge),
          IconButton(
            tooltip: 'Tăng $label',
            onPressed: value < 12
                ? () => setState(() => update(value + 1))
                : null,
            icon: const Icon(Icons.add_circle_outline),
          ),
        ],
      ),
    ),
  );

  void _toggle<T>(Set<T> values, T item) => setState(() {
    if (!values.add(item)) values.remove(item);
  });

  static const _visuals = <String, IconData>{
    'traditional_market': Icons.storefront,
    'supermarket': Icons.shopping_cart_outlined,
    'convenience_store': Icons.local_convenience_store,
    'organic_market': Icons.eco_outlined,
    'breakfast': Icons.wb_twilight,
    'lunch': Icons.wb_sunny_outlined,
    'dinner': Icons.dark_mode_outlined,
    'snack': Icons.apple,
    'family': Icons.family_restroom,
    'fresh': Icons.spa,
    'budget': Icons.savings_outlined,
    'quick_easy': Icons.timer_outlined,
    'high_protein': Icons.fitness_center,
    'comfort': Icons.soup_kitchen,
    'none': Icons.balance,
    'eat_clean': Icons.local_florist,
    'vegetarian': Icons.egg_alt,
    'vegan': Icons.eco,
    'keto': Icons.set_meal,
    'low_carb': Icons.grain,
    'mediterranean': Icons.waves,
    'glp1': Icons.favorite_border,
    'seafood': Icons.set_meal,
    'shellfish': Icons.water,
    'peanut': Icons.grain,
    'dairy': Icons.local_drink,
    'egg': Icons.egg_outlined,
    'soy': Icons.grass,
    'sesame': Icons.scatter_plot,
    'gluten': Icons.bakery_dining,
    'milk': Icons.local_drink,
    'rice': Icons.rice_bowl,
    'brown_rice': Icons.rice_bowl,
    'fish': Icons.set_meal,
    'bread': Icons.bakery_dining,
    'apple': Icons.apple,
    'chicken': Icons.restaurant,
    'pork': Icons.restaurant,
    'beef': Icons.restaurant,
    'oats': Icons.breakfast_dining,
    'yogurt': Icons.icecream,
  };
  static const _photos = {
    'breakfast': 'meal_breakfast',
    'lunch': 'meal_lunch',
    'dinner': 'meal_dinner',
    'snack': 'meal_snack',
    'family': 'food_kho_xao',
    'quick_easy': 'food_mon_banh',
    'fresh': 'food_goi_nom',
    'budget': 'food_com_xoi',
    'high_protein': 'food_chien_nuong',
    'comfort': 'food_canh_lau',
  };
  static const _short = {
    'traditional_market': 'Chợ',
    'supermarket': 'Siêu thị',
    'organic_market': 'Chợ hữu cơ',
    'convenience_store': 'Tiện lợi',
    'family': 'Cơm nhà',
    'quick_easy': 'Dưới 20 phút',
    'fresh': 'Ít dầu',
    'budget': 'Tiết kiệm',
    'comfort': 'Ấm bụng',
    'high_protein': 'Giàu đạm',
  };

  Widget _tiles(
    List<OptionMeta> options,
    Set<String> selected, {
    ValueChanged<String>? choose,
  }) => LayoutBuilder(
    builder: (context, box) {
      final count = box.maxWidth >= 560 ? 4 : 2;
      return Wrap(
        spacing: 10,
        runSpacing: 10,
        children: [
          for (final option in options)
            SizedBox(
              width: (box.maxWidth - 10 * (count - 1)) / count,
              child: _tile(
                option,
                selected.contains(option.id),
                () => choose != null
                    ? choose(option.id)
                    : _toggle(selected, option.id),
              ),
            ),
        ],
      );
    },
  );

  Widget _tile(OptionMeta option, bool active, VoidCallback tap) {
    final photo = _photos[option.id];
    final accent = AppTheme.isDark(context)
        ? const Color(0xff76e5b3)
        : AppTheme.primaryDark;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(18),
      side: BorderSide(
        color: active ? accent : AppTheme.borderColorOf(context),
        width: active ? 2 : 1,
      ),
    );
    return Semantics(
      selected: active,
      button: true,
      child: Tooltip(
        message: option.subtitle,
        child: Material(
          shape: shape,
          clipBehavior: Clip.antiAlias,
          color: active
              ? Color.alphaBlend(
                  accent.withValues(alpha: .10),
                  AppTheme.surfaceOf(context),
                )
              : AppTheme.surfaceOf(context),
          child: InkWell(
            onTap: tap,
            child: Stack(
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (photo != null)
                      Ink.image(
                        image: AssetImage('assets/images/food/$photo.jpg'),
                        height: 90,
                        fit: BoxFit.cover,
                      )
                    else
                      Padding(
                        padding: const EdgeInsets.only(top: 18),
                        child: Icon(
                          _visuals[option.id],
                          size: 34,
                          color: accent,
                        ),
                      ),
                    Padding(
                      padding: const EdgeInsets.all(10),
                      child: Text(
                        _short[option.id] ?? option.label,
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                ),
                Positioned(
                  right: 7,
                  top: 7,
                  child: AnimatedScale(
                    scale: active ? 1 : .8,
                    duration: const Duration(milliseconds: 140),
                    child: CircleAvatar(
                      radius: 11,
                      backgroundColor: active
                          ? AppTheme.primaryDark
                          : Colors.white,
                      child: Icon(
                        active ? Icons.check : Icons.circle_outlined,
                        color: active ? Colors.white : Colors.black45,
                        size: 19,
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

  Widget _ingredients(bool pantry) {
    final options = pantry
        ? kPantryIngredientOptions
        : kDislikeIngredientOptions;
    final chosen = pantry ? _pantryIngredients : _dislikedIngredients;
    final query = foldVietnamese(pantry ? _pantryQuery : _dislikeQuery).trim();
    final matches = options.where(
      (o) => foldVietnamese(o.label).contains(query),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: pantry
              ? _pantrySearchController
              : _dislikeSearchController,
          decoration: InputDecoration(
            prefixIcon: const Icon(Icons.search),
            labelText: 'Tìm nguyên liệu',
            suffixText: '${chosen.length} đã chọn',
          ),
          onChanged: (v) => setState(() {
            if (pantry) {
              _pantryQuery = v;
            } else {
              _dislikeQuery = v;
            }
          }),
        ),
        const SizedBox(height: 12),
        if (matches.isEmpty) const Text('Không tìm thấy nguyên liệu.'),
        Wrap(
          spacing: 8,
          children: [
            for (final o in matches)
              FilterChip(
                avatar: Icon(_visuals[o.id] ?? Icons.eco_outlined, size: 18),
                label: Text(o.label),
                selected: chosen.contains(o.id),
                onSelected: (_) => _toggle(chosen, o.id),
              ),
          ],
        ),
      ],
    );
  }

  List<Widget> _content() {
    switch (_currentStep) {
      case 0:
        return [
          _counter(
            'Người lớn',
            Icons.person_outline,
            _adults,
            1,
            (v) => _adults = v,
          ),
          _counter(
            'Trẻ em',
            Icons.child_care,
            _children,
            0,
            (v) => _children = v,
          ),
          _heading('Bạn thường mua ở đâu?'),
          _tiles(kShoppingChannelOptions, _shoppingChannels),
        ];
      case 1:
        return [
          _tiles(kMealTypeOptions, _selectedMeals),
          _heading('Ngày trong tuần'),
          Wrap(
            spacing: 6,
            children: [
              for (final day in kDayLabels.entries)
                FilterChip(
                  label: Text(day.value),
                  selected: _selectedDays.contains(day.key),
                  onSelected: (_) => _toggle(_selectedDays, day.key),
                ),
            ],
          ),
        ];
      case 2:
        return [_tiles(kVibeOptions, _vibes)];
      case 3:
        return [
          _tiles(kDietOptions, {
            _diet,
          }, choose: (id) => setState(() => _diet = id)),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Mục tiêu calo mỗi ngày'),
            value: _hasCalorieGoal,
            onChanged: (v) => setState(() => _hasCalorieGoal = v),
          ),
          if (_hasCalorieGoal) ...[
            Text(
              '$_dailyCalorieTarget kcal / người lớn',
              textAlign: TextAlign.center,
            ),
            Slider(
              value: _dailyCalorieTarget.toDouble(),
              min: 1200,
              max: 3500,
              divisions: 46,
              onChanged: (v) => setState(() => _dailyCalorieTarget = v.round()),
            ),
          ],
        ];
      case 4:
        return [
          ApplianceSelectionGrid(
            options: kApplianceOptions,
            selectedIds: _appliances,
            onToggle: (id) => setState(() {
              if (id == 'no_cook') {
                _appliances = {'no_cook'};
                return;
              }
              _appliances.remove('no_cook');
              if (!_appliances.add(id)) _appliances.remove(id);
            }),
          ),
        ];
      case 5:
        return [
          _heading('Dị ứng'),
          _tiles(kAllergenOptions, _allergens),
          _heading('Không thích'),
          _ingredients(false),
        ];
      case 6:
        return [
          if (widget.sourceDish != null)
            Text(
              'Từ nhật ký · ${widget.sourceDish}',
              style: Theme.of(context).textTheme.titleMedium,
            ),
          const Text('Bạn còn đủ nguyên liệu nào cho cả kế hoạch?'),
          if (widget.suggestedPantry.isNotEmpty) ...[
            Wrap(
              spacing: 8,
              children: [
                for (final option in kPantryIngredientOptions)
                  if (widget.suggestedPantry.contains(option.id))
                    FilterChip(
                      key: ValueKey('suggested_${option.id}'),
                      label: Text(option.label),
                      selected: _pantryIngredients.contains(option.id),
                      onSelected: (_) => _toggle(_pantryIngredients, option.id),
                    ),
              ],
            ),
            _heading('Tất cả nguyên liệu'),
          ],
          const SizedBox(height: 12),
          _ingredients(true),
        ];
      default:
        return [
          const Icon(
            Icons.account_balance_wallet_outlined,
            size: 64,
            color: AppTheme.primary,
          ),
          Text(
            formatVnd(_budgetVnd),
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          Slider(
            value: _budgetVnd.toDouble(),
            min: 30000,
            max: 2500000,
            divisions: 247,
            onChanged: (v) => setState(() => _budgetVnd = v.round()),
          ),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            children: [
              for (final v in [150000, 350000, 500000, 1000000])
                ChoiceChip(
                  label: Text(formatVnd(v)),
                  selected: _budgetVnd == v,
                  onSelected: (_) => setState(() => _budgetVnd = v),
                ),
            ],
          ),
          _heading('Kế hoạch của bạn'),
          ListTile(
            leading: const Icon(Icons.people_alt_outlined),
            title: Text('$_adults người lớn · $_children trẻ em'),
            onTap: () => _goToStep(0),
          ),
          ListTile(
            leading: const Icon(Icons.calendar_month),
            title: Text(
              '${_selectedDays.length} ngày · ${_selectedMeals.length} bữa/ngày',
            ),
            onTap: () => _goToStep(1),
          ),
          ListTile(
            leading: const Icon(Icons.kitchen_outlined),
            title: Text('${_pantryIngredients.length} nguyên liệu có sẵn'),
            onTap: () => _goToStep(6),
          ),
        ];
    }
  }
}
