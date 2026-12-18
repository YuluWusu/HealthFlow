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

/// Màn hình khảo sát tương tác 12 bước giúp cá nhân hóa thực đơn thông minh
/// và danh sách đi chợ theo gia đình, thiết bị bếp, chế độ ăn và ngân sách.
class MealPlannerWizardScreen extends StatefulWidget {
  const MealPlannerWizardScreen({
    super.key,
    this.initialProfile,
    this.initialStep = 0,
  });

  final MealPlannerProfile? initialProfile;
  final int initialStep;

  @override
  State<MealPlannerWizardScreen> createState() =>
      _MealPlannerWizardScreenState();
}

class _MealPlannerWizardScreenState extends State<MealPlannerWizardScreen> {
  static const int _totalSteps = 12;

  static const List<String> _stepShortTitles = [
    'Nơi mua sắm',
    'Số người ăn',
    'Bữa gợi ý',
    'Ngày nấu',
    'Thiết bị bếp',
    'Chế độ ăn',
    'Vibe bữa ăn',
    'Mục tiêu Calo',
    'Dị ứng',
    'Không thích',
    'Có sẵn ở bếp',
    'Ngân sách',
  ];

  static const List<String> _canonicalMealOrder = [
    'breakfast',
    'lunch',
    'dinner',
    'snack',
  ];

  late int _currentStep;
  late final PageController _pageController;
  final ScrollController _pillScrollController = ScrollController();
  final TextEditingController _dislikeSearchController = TextEditingController();
  final TextEditingController _pantrySearchController = TextEditingController();

  bool _didInitDependencies = false;
  bool _isGenerating = false;
  bool _calorieManuallyAdjusted = false;
  int? _profileCalorieGoal;

  // Trạng thái 12 bước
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
    _pageController = PageController(initialPage: _currentStep);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _scrollPillIntoView(_currentStep, animate: false);
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_didInitDependencies) return;
    _didInitDependencies = true;

    final user =
        context.getInheritedWidgetOfExactType<AuthScope>()?.notifier?.currentUser;
    final nutrition =
        context.getInheritedWidgetOfExactType<AppScope>()?.notifier?.nutrition;
    _profileCalorieGoal = user?.dailyCalorieGoal;

    final startingProfile = widget.initialProfile ??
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
      final validDays =
          startingProfile.selectedDays.where((d) => d >= 1 && d <= 7).toSet();
      _selectedDays = validDays.isNotEmpty ? validDays : {1, 2, 3, 4, 5, 6, 7};
      _appliances = startingProfile.appliances.isNotEmpty
          ? startingProfile.appliances.toSet()
          : {'no_cook'};
      _diet = kDietOptions.any((d) => d.id == startingProfile.diet)
          ? startingProfile.diet
          : 'none';
      _vibes = startingProfile.vibes.toSet();
      _hasCalorieGoal = startingProfile.hasCalorieGoal;
      _dailyCalorieTarget =
          startingProfile.dailyCalorieTarget.clamp(1200, 3500);
      _calorieManuallyAdjusted = startingProfile.hasCalorieGoal;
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
    _pageController.dispose();
    _pillScrollController.dispose();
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
      selectedDays: orderedDays.isEmpty ? const [1, 2, 3, 4, 5, 6, 7] : orderedDays,
      appliances:
          orderedAppliances.isEmpty ? const ['no_cook'] : orderedAppliances,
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
        SnackBar(
          content: Text(message),
          duration: const Duration(seconds: 3),
        ),
      );
  }

  String? _validateStep(int stepIndex) {
    switch (stepIndex) {
      case 0:
        if (_shoppingChannels.isEmpty) {
          return 'Vui lòng chọn ít nhất 1 kênh mua sắm.';
        }
        return null;
      case 2:
        if (_selectedMeals.isEmpty) {
          return 'Vui lòng chọn ít nhất 1 bữa ăn muốn gợi ý.';
        }
        return null;
      case 3:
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

  void _scrollPillIntoView(int stepIndex, {bool animate = true}) {
    if (!_pillScrollController.hasClients) return;
    final position = _pillScrollController.position;
    final targetOffset =
        ((stepIndex * 54.0) - (position.viewportDimension / 2) + 27.0)
            .clamp(0.0, position.maxScrollExtent);
    if (animate) {
      _pillScrollController.animateTo(
        targetOffset,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
      );
    } else {
      _pillScrollController.jumpTo(targetOffset);
    }
  }

  void _goToStep(int targetStep) {
    final clamped = targetStep.clamp(0, _totalSteps - 1);
    if (clamped == _currentStep) return;
    final isAdjacent = (clamped - _currentStep).abs() == 1;
    setState(() => _currentStep = clamped);
    _scrollPillIntoView(clamped);
    if (_pageController.hasClients) {
      if (isAdjacent) {
        _pageController.animateToPage(
          clamped,
          duration: const Duration(milliseconds: 240),
          curve: Curves.easeOutCubic,
        );
      } else {
        _pageController.jumpToPage(clamped);
      }
    }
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
      final plan = SmartMealPlannerEngine.generate(
        catalog: recipes,
        profile: profile,
        holistic: holistic,
      );

      if (!mounted) return;
      await Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => MealPlanResultScreen(
            initialPlan: plan,
            initialProfile: profile,
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _isGenerating = false);
      _showNotice('Không thể tạo thực đơn lúc này: $e');
    }
  }

  String _formatMultiplier(double value) {
    final rounded = (value * 100).round() / 100;
    if ((rounded - rounded.roundToDouble()).abs() < 0.001) {
      return rounded.toStringAsFixed(1);
    }
    if ((rounded * 10 - (rounded * 10).roundToDouble()).abs() < 0.01) {
      return rounded.toStringAsFixed(1);
    }
    return rounded.toStringAsFixed(2);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = AppTheme.isDark(context);
    final bg = AppTheme.backgroundOf(context);
    final surface = AppTheme.surfaceOf(context);
    final border = AppTheme.borderColorOf(context);
    final accent = Theme.of(context).colorScheme.primary;
    final isLandscape =
        MediaQuery.orientationOf(context) == Orientation.landscape;

    return Scaffold(
      backgroundColor: bg,
      body: Column(
        children: [
          // Thanh tiêu đề, tiến độ và dải nhảy nhanh B1..B12
          Container(
            decoration: BoxDecoration(
              color: surface,
              border: Border(bottom: BorderSide(color: border)),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.04),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  12,
                  isLandscape ? 4 : 8,
                  16,
                  isLandscape ? 8 : 10,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        IconButton(
                          tooltip: 'Đóng thiết lập',
                          onPressed: _isGenerating
                              ? null
                              : () => Navigator.of(context).maybePop(),
                          icon: Icon(
                            Icons.arrow_back_ios_new_rounded,
                            size: 19,
                            color: AppTheme.textPrimaryOf(context),
                          ),
                        ),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'Bước ${_currentStep + 1} / $_totalSteps',
                                style: TextStyle(
                                  fontFamily: AppTheme.fontFamily,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                  color: AppTheme.textPrimaryOf(context),
                                ),
                              ),
                              Text(
                                _stepShortTitles[_currentStep],
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontFamily: AppTheme.fontFamily,
                                  fontSize: 12,
                                  color: AppTheme.textSecondaryOf(context),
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
                            color: accent.withValues(alpha: isDark ? 0.20 : 0.10),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            '${(((_currentStep + 1) / _totalSteps) * 100).round()}%',
                            style: TextStyle(
                              fontFamily: AppTheme.fontFamily,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: accent,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    TweenAnimationBuilder<double>(
                      tween: Tween<double>(
                        begin: 0,
                        end: (_currentStep + 1) / _totalSteps,
                      ),
                      duration: const Duration(milliseconds: 240),
                      curve: Curves.easeOutCubic,
                      builder: (context, value, _) {
                        return ClipRRect(
                          borderRadius: BorderRadius.circular(999),
                          child: LinearProgressIndicator(
                            value: value,
                            minHeight: 5,
                            backgroundColor: isDark
                                ? Colors.white.withValues(alpha: 0.08)
                                : Colors.black.withValues(alpha: 0.06),
                            valueColor: AlwaysStoppedAnimation<Color>(accent),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      height: 32,
                      child: ListView.separated(
                        controller: _pillScrollController,
                        scrollDirection: Axis.horizontal,
                        itemCount: _totalSteps,
                        separatorBuilder: (_, _) => const SizedBox(width: 6),
                        itemBuilder: (context, index) {
                          final isCurrent = index == _currentStep;
                          final isPassed = index < _currentStep;
                          return Tooltip(
                            message:
                                'Bước ${index + 1}: ${_stepShortTitles[index]}',
                            child: Material(
                              color: Colors.transparent,
                              child: InkWell(
                                key: ValueKey('wizard_step_pill_$index'),
                                borderRadius: BorderRadius.circular(999),
                                onTap: _isGenerating
                                    ? null
                                    : () => _goToStep(index),
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 180),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 11,
                                    vertical: 5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isCurrent
                                        ? accent
                                        : isPassed
                                            ? accent.withValues(
                                                alpha: isDark ? 0.22 : 0.12,
                                              )
                                            : AppTheme.elevatedSurfaceOf(
                                                context,
                                              ),
                                    borderRadius: BorderRadius.circular(999),
                                    border: Border.all(
                                      color: isCurrent
                                          ? accent
                                          : isPassed
                                              ? accent.withValues(alpha: 0.35)
                                              : border,
                                    ),
                                  ),
                                  child: Center(
                                    child: Text(
                                      'B${index + 1}',
                                      style: TextStyle(
                                        fontFamily: AppTheme.fontFamily,
                                        fontSize: 12,
                                        fontWeight: isCurrent
                                            ? FontWeight.w700
                                            : FontWeight.w600,
                                        color: isCurrent
                                            ? Colors.white
                                            : isPassed
                                                ? accent
                                                : AppTheme.textSecondaryOf(
                                                    context,
                                                  ),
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
                  ],
                ),
              ),
            ),
          ),

          // Nội dung 12 bước
          Expanded(
            child: PageView(
              controller: _pageController,
              physics: const NeverScrollableScrollPhysics(),
              children: [
                _buildStep1ShoppingChannels(),
                _buildStep2PeopleCount(),
                _buildStep3MealTypes(),
                _buildStep4DaysOfWeek(),
                _buildStep5Appliances(),
                _buildStep6Diet(),
                _buildStep7Vibes(),
                _buildStep8CalorieGoal(),
                _buildStep9Allergens(),
                _buildStep10Dislikes(),
                _buildStep11Pantry(),
                _buildStep12Budget(),
              ],
            ),
          ),

          // Thanh hành động cố định dưới cùng
          Container(
            decoration: BoxDecoration(
              color: surface,
              border: Border(top: BorderSide(color: border)),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: isDark ? 0.28 : 0.05),
                  blurRadius: 12,
                  offset: const Offset(0, -4),
                ),
              ],
            ),
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                child: Row(
                  children: [
                    if (_currentStep > 0) ...[
                      OutlinedButton.icon(
                        onPressed: _isGenerating ? null : _handleBack,
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 14,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                          side: BorderSide(color: border),
                          foregroundColor: AppTheme.textPrimaryOf(context),
                        ),
                        icon: const Icon(Icons.arrow_back_rounded, size: 18),
                        label: const Text(
                          'Quay lại',
                          style: TextStyle(
                            fontFamily: AppTheme.fontFamily,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                    ],
                    Expanded(
                      child: FilledButton(
                        onPressed: _isGenerating
                            ? null
                            : (_currentStep < _totalSteps - 1
                                ? _handleNext
                                : _submitWizard),
                        style: FilledButton.styleFrom(
                          backgroundColor: accent,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 14,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: _isGenerating
                            ? const Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2.2,
                                      color: Colors.white,
                                    ),
                                  ),
                                  SizedBox(width: 10),
                                  Flexible(
                                    child: Text(
                                      'Đang tạo thực đơn...',
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontFamily: AppTheme.fontFamily,
                                        fontSize: 15,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ],
                              )
                            : FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    if (_currentStep == _totalSteps - 1) ...[
                                      const Icon(
                                        Icons.auto_awesome_rounded,
                                        size: 18,
                                      ),
                                      const SizedBox(width: 8),
                                    ],
                                    Text(
                                      _currentStep < _totalSteps - 1
                                          ? 'Tiếp theo'
                                          : 'Tạo thực đơn thông minh',
                                      style: const TextStyle(
                                        fontFamily: AppTheme.fontFamily,
                                        fontSize: 15,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    if (_currentStep < _totalSteps - 1) ...[
                                      const SizedBox(width: 6),
                                      const Icon(
                                        Icons.arrow_forward_rounded,
                                        size: 18,
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                      ),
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

  // ---------------------------------------------------------------------------
  // Bước 1 — Kênh mua sắm
  // ---------------------------------------------------------------------------
  Widget _buildStep1ShoppingChannels() {
    final preview = _buildProfile();
    final multiplier = preview.priceMultiplier;
    final pct = ((multiplier - 1.0) * 100).round();
    final multiplierSummary = pct == 0
        ? '${_formatMultiplier(multiplier)}x (Giá gốc)'
        : '${_formatMultiplier(multiplier)}x (${pct > 0 ? '+' : ''}$pct%)';

    return _StepScrollFrame(
      icon: Icons.shopping_bag_rounded,
      accent: AppTheme.primary,
      title: 'Bạn thường mua sắm ở đâu?',
      subtitle:
          'Chọn một hoặc nhiều nơi hay đi chợ để hệ thống ước lượng sát chi phí thực tế.',
      children: [
        for (final option in kShoppingChannelOptions)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _SelectableOptionCard(
              title: option.label,
              subtitle: option.subtitle,
              icon: _shoppingIcon(option.id),
              accent: _shoppingAccent(option.id),
              selected: _shoppingChannels.contains(option.id),
              trailingBadge: option.priceMultiplier <= 1.0
                  ? '1.00x'
                  : '+${((option.priceMultiplier - 1.0) * 100).round()}%',
              onTap: () {
                setState(() {
                  if (_shoppingChannels.contains(option.id)) {
                    if (_shoppingChannels.length == 1) {
                      _showNotice('Vui lòng giữ ít nhất 1 kênh mua sắm.');
                      return;
                    }
                    _shoppingChannels.remove(option.id);
                  } else {
                    _shoppingChannels.add(option.id);
                  }
                });
              },
            ),
          ),
        const SizedBox(height: 4),
        _InfoBannerCard(
          icon: Icons.calculate_rounded,
          accent: AppTheme.blue,
          title: 'Hệ số giá trung bình: $multiplierSummary',
          body:
              'Chi phí nguyên liệu trong danh sách đi chợ sẽ nhân theo hệ số này (tính bình quân nếu bạn chọn nhiều kênh). Dữ liệu hoàn toàn ngoại tuyến, không dẫn ra website ngoài.',
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // Bước 2 — Số người ăn
  // ---------------------------------------------------------------------------
  Widget _buildStep2PeopleCount() {
    final multiplier = _adults + 0.6 * _children;
    final detailText = _children > 0
        ? '$_adults người lớn + $_children trẻ em × 0.6'
        : '$_adults người lớn';

    return _StepScrollFrame(
      icon: Icons.groups_rounded,
      accent: AppTheme.blue,
      title: 'Bao nhiêu người ăn?',
      subtitle:
          'Định lượng từng nguyên liệu và chi phí sẽ tự động nhân theo số khẩu phần của gia đình.',
      children: [
        _StepperPersonCard(
          title: 'Người lớn',
          subtitle: 'Khẩu phần tiêu chuẩn (1.0x / người)',
          icon: Icons.person_rounded,
          accent: AppTheme.primary,
          value: _adults,
          minValue: 1,
          maxValue: 12,
          minusKey: const ValueKey('adults_minus'),
          plusKey: const ValueKey('adults_plus'),
          onChanged: (next) => setState(() => _adults = next),
        ),
        const SizedBox(height: 12),
        _StepperPersonCard(
          title: 'Trẻ em',
          subtitle: 'Tính 0.6 khẩu phần người lớn mỗi bé',
          icon: Icons.child_care_rounded,
          accent: AppTheme.orange,
          value: _children,
          minValue: 0,
          maxValue: 12,
          minusKey: const ValueKey('children_minus'),
          plusKey: const ValueKey('children_plus'),
          onChanged: (next) => setState(() => _children = next),
        ),
        const SizedBox(height: 14),
        _InfoBannerCard(
          icon: Icons.scale_rounded,
          accent: AppTheme.primary,
          title:
              'Hệ số khẩu phần: ${_formatMultiplier(multiplier)}x ($detailText)',
          body:
              'Ví dụ: món 100g thịt cho 1 người lớn sẽ tự quy đổi thành ${(100 * multiplier).round()}g cho cả nhà.',
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // Bước 3 — Bữa ăn muốn gợi ý
  // ---------------------------------------------------------------------------
  Widget _buildStep3MealTypes() {
    const shareBadges = {
      'breakfast': '~25% calo',
      'lunch': '~35% calo',
      'dinner': '~30% calo',
      'snack': '~10% calo',
    };

    return _StepScrollFrame(
      icon: Icons.restaurant_rounded,
      accent: AppTheme.orange,
      title: 'Bạn muốn gợi ý bữa nào?',
      subtitle:
          'Chọn ít nhất 1 buổi trong ngày để hệ thống lên lịch món và phân bổ năng lượng.',
      children: [
        for (final option in kMealTypeOptions)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _SelectableOptionCard(
              title: option.label,
              subtitle: option.subtitle,
              icon: _mealIcon(option.id),
              accent: _mealAccent(option.id),
              selected: _selectedMeals.contains(option.id),
              trailingBadge: shareBadges[option.id],
              onTap: () {
                setState(() {
                  if (_selectedMeals.contains(option.id)) {
                    if (_selectedMeals.length == 1) {
                      _showNotice('Vui lòng chọn ít nhất 1 bữa ăn.');
                      return;
                    }
                    _selectedMeals.remove(option.id);
                  } else {
                    _selectedMeals.add(option.id);
                  }
                });
              },
            ),
          ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // Bước 4 — Ngày nấu trong tuần
  // ---------------------------------------------------------------------------
  Widget _buildStep4DaysOfWeek() {
    final isAllWeek = _selectedDays.length == 7;
    final isWeekdays = _selectedDays.length == 5 &&
        [1, 2, 3, 4, 5].every(_selectedDays.contains);
    final isWeekend =
        _selectedDays.length == 2 && _selectedDays.contains(6) && _selectedDays.contains(7);
    final accent = Theme.of(context).colorScheme.primary;
    final isDark = AppTheme.isDark(context);

    return _StepScrollFrame(
      icon: Icons.calendar_month_rounded,
      accent: AppTheme.purple,
      title: 'Ngày nào trong tuần bạn nấu?',
      subtitle:
          'Chọn nhanh theo nhóm hoặc chạm từng thứ từ T2 đến CN để khớp lịch sinh hoạt.',
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _QuickPresetChip(
              label: 'Cả tuần',
              selected: isAllWeek,
              onTap: () =>
                  setState(() => _selectedDays = {1, 2, 3, 4, 5, 6, 7}),
            ),
            _QuickPresetChip(
              label: 'Ngày trong tuần T2–T6',
              selected: isWeekdays,
              onTap: () => setState(() => _selectedDays = {1, 2, 3, 4, 5}),
            ),
            _QuickPresetChip(
              label: 'Cuối tuần',
              selected: isWeekend,
              onTap: () => setState(() => _selectedDays = {6, 7}),
            ),
          ],
        ),
        const SizedBox(height: 14),
        LayoutBuilder(
          builder: (context, constraints) {
            final tileWidth = constraints.maxWidth >= 560
                ? (constraints.maxWidth - 6 * 8) / 7
                : (constraints.maxWidth - 3 * 8) / 4;
            return Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (var day = 1; day <= 7; day++)
                  SizedBox(
                    width: tileWidth,
                    child: _DaySelectTile(
                      shortLabel: kDayLabels[day] ?? 'T$day',
                      fullLabel: kFullDayLabels[day] ?? '',
                      selected: _selectedDays.contains(day),
                      onTap: () {
                        setState(() {
                          if (_selectedDays.contains(day)) {
                            if (_selectedDays.length == 1) {
                              _showNotice(
                                'Vui lòng chọn ít nhất 1 ngày trong tuần.',
                              );
                              return;
                            }
                            _selectedDays.remove(day);
                          } else {
                            _selectedDays.add(day);
                          }
                        });
                      },
                    ),
                  ),
              ],
            );
          },
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: accent.withValues(alpha: isDark ? 0.16 : 0.08),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: accent.withValues(alpha: 0.25)),
          ),
          child: Row(
            children: [
              Icon(Icons.event_available_rounded, size: 20, color: accent),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Đã chọn ${_selectedDays.length} ngày/tuần • Tổng ${_selectedDays.length * _selectedMeals.length} bữa ăn sẽ được lập kế hoạch.',
                  style: TextStyle(
                    fontFamily: AppTheme.fontFamily,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.textPrimaryOf(context),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // Bước 5 — Thiết bị bếp (Lưới thẻ minh họa trực quan)
  // ---------------------------------------------------------------------------
  Widget _buildStep5Appliances() {
    return _StepScrollFrame(
      icon: Icons.kitchen_rounded,
      accent: AppTheme.orange,
      title: 'Trong bếp bạn có thiết bị gì?',
      subtitle:
          'Chỉ những món làm được bằng thiết bị bạn có mới xuất hiện trong thực đơn.',
      children: [
        ApplianceSelectionGrid(
          options: kApplianceOptions,
          selectedIds: _appliances,
          onToggle: (id) {
            setState(() {
              if (_appliances.contains(id)) {
                if (_appliances.length == 1) {
                  _showNotice(
                    'Cần giữ ít nhất 1 lựa chọn (hoặc chọn "Không cần nấu" nếu không dùng bếp).',
                  );
                  return;
                }
                _appliances.remove(id);
              } else {
                _appliances.add(id);
              }
            });
          },
        ),
        const SizedBox(height: 14),
        _InfoBannerCard(
          icon: Icons.eco_rounded,
          accent: const Color(0xFF0D9488),
          title: 'Mẹo cho góc bếp tối giản',
          body:
              'Nếu hiện không có thiết bị nấu (0 thiết bị), hãy chọn "Không cần nấu" — bạn vẫn nhận đầy đủ các món salad, bánh mì và sữa chua ăn liền.',
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // Bước 6 — Chế độ ăn
  // ---------------------------------------------------------------------------
  Widget _buildStep6Diet() {
    return _StepScrollFrame(
      icon: Icons.spa_rounded,
      accent: AppTheme.primary,
      title: 'Chế độ ăn của bạn?',
      subtitle:
          'Chọn 1 chế độ ăn ưu tiên; bộ lọc nghiêm ngặt đảm bảo không lẫn nguyên liệu trái quy tắc.',
      children: [
        for (final option in kDietOptions)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _SelectableOptionCard(
              title: option.label,
              subtitle: option.subtitle,
              icon: _dietIcon(option.id),
              accent: _dietAccent(option.id),
              selected: _diet == option.id,
              isRadio: true,
              onTap: () => setState(() => _diet = option.id),
            ),
          ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // Bước 7 — Vibe ăn uống
  // ---------------------------------------------------------------------------
  Widget _buildStep7Vibes() {
    return _StepScrollFrame(
      icon: Icons.auto_awesome_rounded,
      accent: AppTheme.pink,
      title: 'Vibe ăn uống của bạn?',
      subtitle:
          'Chọn một hoặc nhiều phong cách bạn muốn ưu tiên (có thể bỏ qua nếu muốn đa dạng tối đa).',
      children: [
        for (final option in kVibeOptions)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _SelectableOptionCard(
              title: option.label,
              subtitle: option.subtitle,
              icon: _vibeIcon(option.id),
              accent: _vibeAccent(option.id),
              selected: _vibes.contains(option.id),
              onTap: () {
                setState(() {
                  if (_vibes.contains(option.id)) {
                    _vibes.remove(option.id);
                  } else {
                    _vibes.add(option.id);
                  }
                });
              },
            ),
          ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // Bước 8 — Định hướng Calories
  // ---------------------------------------------------------------------------
  Widget _buildStep8CalorieGoal() {
    final isDark = AppTheme.isDark(context);
    final accent = Theme.of(context).colorScheme.primary;
    final profileGoal = _profileCalorieGoal;

    const weights = {
      'breakfast': 0.25,
      'lunch': 0.35,
      'dinner': 0.30,
      'snack': 0.10,
    };
    final activeMeals = [
      for (final m in _canonicalMealOrder)
        if (_selectedMeals.contains(m)) m,
    ];
    final totalWeight = activeMeals.fold<double>(
      0.0,
      (sum, m) => sum + (weights[m] ?? 0.25),
    );

    return _StepScrollFrame(
      icon: Icons.local_fire_department_rounded,
      accent: AppTheme.orange,
      title: 'Bạn có định hướng Calories không?',
      subtitle:
          'Nếu bật mục tiêu calo, hệ thống sẽ ưu tiên món có năng lượng sát với nhu cầu hằng ngày.',
      children: [
        _SelectableOptionCard(
          title: 'Có, tôi có mục tiêu',
          subtitle: 'Điều chỉnh thanh trượt từ 1.200 đến 3.500 kcal/ngày',
          icon: Icons.track_changes_rounded,
          accent: AppTheme.primary,
          selected: _hasCalorieGoal,
          isRadio: true,
          onTap: () {
            setState(() {
              if (!_hasCalorieGoal &&
                  !_calorieManuallyAdjusted &&
                  profileGoal != null) {
                _dailyCalorieTarget = profileGoal.clamp(1200, 3500);
              }
              _hasCalorieGoal = true;
            });
          },
        ),
        const SizedBox(height: 10),
        _SelectableOptionCard(
          title: 'Không, ăn thoải mái',
          subtitle: 'Không ràng buộc ngưỡng calo, tập trung khẩu vị & chi phí',
          icon: Icons.self_improvement_rounded,
          accent: AppTheme.blue,
          selected: !_hasCalorieGoal,
          isRadio: true,
          onTap: () => setState(() => _hasCalorieGoal = false),
        ),
        AnimatedCrossFade(
          firstChild: const SizedBox.shrink(),
          secondChild: Padding(
            padding: const EdgeInsets.only(top: 14),
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppTheme.surfaceOf(context),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: AppTheme.borderColorOf(context)),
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
                              'Mục tiêu mỗi ngày',
                              style: TextStyle(
                                fontFamily: AppTheme.fontFamily,
                                fontSize: 13,
                                color: AppTheme.textSecondaryOf(context),
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '$_dailyCalorieTarget kcal/ngày',
                              style: TextStyle(
                                fontFamily: AppTheme.fontFamily,
                                fontSize: 22,
                                fontWeight: FontWeight.w800,
                                color: accent,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (profileGoal != null)
                        ActionChip(
                          avatar: Icon(
                            Icons.person_outline_rounded,
                            size: 16,
                            color: accent,
                          ),
                          label: const Text('Đặt theo hồ sơ'),
                          labelStyle: TextStyle(
                            fontFamily: AppTheme.fontFamily,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: accent,
                          ),
                          backgroundColor:
                              accent.withValues(alpha: isDark ? 0.18 : 0.10),
                          side: BorderSide(
                            color: accent.withValues(alpha: 0.35),
                          ),
                          onPressed: () {
                            setState(() {
                              _dailyCalorieTarget =
                                  profileGoal.clamp(1200, 3500);
                              _calorieManuallyAdjusted = true;
                            });
                          },
                        ),
                    ],
                  ),
                  if (profileGoal != null) ...[
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: AppTheme.tintOf(
                          context,
                          AppTheme.lightGreen,
                          AppTheme.primary,
                        ),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        'Mục tiêu trong hồ sơ cá nhân: $profileGoal kcal/ngày',
                        style: TextStyle(
                          fontFamily: AppTheme.fontFamily,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: isDark ? const Color(0xFF6EE7B7) : AppTheme.primaryDark,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 8),
                  Slider(
                    value: _dailyCalorieTarget.clamp(1200, 3500).toDouble(),
                    min: 1200,
                    max: 3500,
                    divisions: 46,
                    label: '$_dailyCalorieTarget kcal',
                    onChanged: (value) {
                      setState(() {
                        _dailyCalorieTarget = (value / 50).round() * 50;
                        _calorieManuallyAdjusted = true;
                      });
                    },
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        '1.200 kcal',
                        style: TextStyle(
                          fontFamily: AppTheme.fontFamily,
                          fontSize: 11.5,
                          color: AppTheme.textSecondaryOf(context),
                        ),
                      ),
                      Text(
                        '3.500 kcal',
                        style: TextStyle(
                          fontFamily: AppTheme.fontFamily,
                          fontSize: 11.5,
                          color: AppTheme.textSecondaryOf(context),
                        ),
                      ),
                    ],
                  ),
                  if (activeMeals.isNotEmpty && totalWeight > 0) ...[
                    const SizedBox(height: 12),
                    Text(
                      'Phân bổ tham khảo theo các bữa đã chọn:',
                      style: TextStyle(
                        fontFamily: AppTheme.fontFamily,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.textSecondaryOf(context),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        for (final meal in activeMeals)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: AppTheme.elevatedSurfaceOf(context),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: AppTheme.borderColorOf(context),
                              ),
                            ),
                            child: Text(
                              '${mealTypeLabel(meal)}: ${(_dailyCalorieTarget * ((weights[meal] ?? 0.25) / totalWeight)).round()} kcal',
                              style: TextStyle(
                                fontFamily: AppTheme.fontFamily,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: AppTheme.textPrimaryOf(context),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
          crossFadeState: _hasCalorieGoal
              ? CrossFadeState.showSecond
              : CrossFadeState.showFirst,
          duration: const Duration(milliseconds: 220),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // Bước 9 — Dị ứng thực phẩm
  // ---------------------------------------------------------------------------
  Widget _buildStep9Allergens() {
    return _StepScrollFrame(
      icon: Icons.shield_rounded,
      accent: AppTheme.danger,
      title: 'Bạn dị ứng với gì không?',
      subtitle:
          'Mọi món chứa tác nhân dị ứng đã chọn sẽ bị loại bỏ tuyệt đối 100%.',
      children: [
        _SelectableOptionCard(
          title: 'Không dị ứng',
          subtitle: 'Tôi có thể ăn đa dạng tất cả nhóm thực phẩm an toàn',
          icon: Icons.verified_user_rounded,
          accent: AppTheme.primary,
          selected: _allergens.isEmpty,
          onTap: () => setState(() => _allergens.clear()),
        ),
        const SizedBox(height: 12),
        for (final option in kAllergenOptions)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _SelectableOptionCard(
              title: option.label,
              subtitle: option.subtitle,
              icon: _allergenIcon(option.id),
              accent: AppTheme.danger,
              selected: _allergens.contains(option.id),
              onTap: () {
                setState(() {
                  if (_allergens.contains(option.id)) {
                    _allergens.remove(option.id);
                  } else {
                    _allergens.add(option.id);
                  }
                });
              },
            ),
          ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // Bước 10 — Nguyên liệu không thích
  // ---------------------------------------------------------------------------
  Widget _buildStep10Dislikes() {
    return _StepScrollFrame(
      icon: Icons.block_rounded,
      accent: AppTheme.danger,
      title: 'Bạn không thích nguyên liệu nào?',
      subtitle:
          'Tìm nhanh (hỗ trợ gõ không dấu) và chọn các nguyên liệu muốn loại khỏi thực đơn.',
      children: [
        _SearchableGroupedIngredients(
          options: kDislikeIngredientOptions,
          selectedIds: _dislikedIngredients,
          groupOrder: const [
            'Rau củ & Rau thơm',
            'Thịt & Hải sản',
            'Gia vị & Khác',
          ],
          searchController: _dislikeSearchController,
          query: _dislikeQuery,
          searchHint: 'Tìm nguyên liệu (vd: hanh tay, ngo ri, kho qua...)',
          selectedBadgeText:
              'Đã loại trừ ${_dislikedIngredients.length} nguyên liệu',
          accent: AppTheme.danger,
          showSubtitleInChips: false,
          onQueryChanged: (val) => setState(() => _dislikeQuery = val),
          onClearAll: () => setState(() => _dislikedIngredients.clear()),
          onToggle: (id) {
            setState(() {
              if (_dislikedIngredients.contains(id)) {
                _dislikedIngredients.remove(id);
              } else {
                _dislikedIngredients.add(id);
              }
            });
          },
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // Bước 11 — Nguyên liệu có sẵn trong bếp
  // ---------------------------------------------------------------------------
  Widget _buildStep11Pantry() {
    return _StepScrollFrame(
      icon: Icons.kitchen_outlined,
      accent: AppTheme.primary,
      title: 'Bếp bạn đã có sẵn nguyên liệu gì rồi?',
      subtitle:
          'Chọn những thứ đang có trong tủ lạnh để dùng trước và tự động trừ khỏi tiền đi chợ.',
      children: [
        _InfoBannerCard(
          icon: Icons.savings_rounded,
          accent: AppTheme.primary,
          title: 'Ưu tiên nấu từ đồ có sẵn & trừ vào chi phí',
          body:
              'Hệ thống sẽ chấm điểm cao cho các món tận dụng được nguyên liệu bạn đã chọn và tách riêng chúng khỏi mục Cần mua thêm.',
        ),
        const SizedBox(height: 12),
        _SearchableGroupedIngredients(
          options: kPantryIngredientOptions,
          selectedIds: _pantryIngredients,
          groupOrder: const [
            'Thịt & Hải sản',
            'Rau củ & Rau thơm',
            'Gia vị & Khác',
          ],
          searchController: _pantrySearchController,
          query: _pantryQuery,
          searchHint: 'Tìm đồ trong tủ lạnh (vd: trung, sua, ga, ca chua...)',
          selectedBadgeText:
              'Đã có sẵn ${_pantryIngredients.length} nguyên liệu',
          accent: AppTheme.primary,
          showSubtitleInChips: true,
          onQueryChanged: (val) => setState(() => _pantryQuery = val),
          onClearAll: () => setState(() => _pantryIngredients.clear()),
          onToggle: (id) {
            setState(() {
              if (_pantryIngredients.contains(id)) {
                _pantryIngredients.remove(id);
              } else {
                _pantryIngredients.add(id);
              }
            });
          },
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // Bước 12 — Ngân sách dự kiến
  // ---------------------------------------------------------------------------
  Widget _buildStep12Budget() {
    final preview = _buildProfile();
    final isMaxPlus = _budgetVnd >= 2000000;
    final budgetHeadline =
        isMaxPlus ? '${formatVnd(_budgetVnd)}+' : formatVnd(_budgetVnd);
    final accent = Theme.of(context).colorScheme.primary;
    final isDark = AppTheme.isDark(context);

    const milestones = <({String label, int amount})>[
      (label: '50k', amount: 50000),
      (label: '150k', amount: 150000),
      (label: '300k', amount: 300000),
      (label: '500k', amount: 500000),
      (label: '1 triệu', amount: 1000000),
      (label: '2 triệu', amount: 2000000),
    ];

    return _StepScrollFrame(
      icon: Icons.account_balance_wallet_rounded,
      accent: AppTheme.primary,
      title: 'Ngân sách dự kiến của bạn?',
      subtitle:
          'Kéo thanh trượt hoặc chọn nhanh mốc ngân sách cho toàn bộ số bữa bạn đã chọn.',
      children: [
        Material(
          color: AppTheme.surfaceOf(context),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: BorderSide(color: AppTheme.borderColorOf(context)),
          ),
          clipBehavior: Clip.antiAlias,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Ngân sách mục tiêu',
                    style: TextStyle(
                      fontFamily: AppTheme.fontFamily,
                      fontSize: 13,
                      color: AppTheme.textSecondaryOf(context),
                    ),
                  ),
                  if (isMaxPlus)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: accent.withValues(alpha: isDark ? 0.22 : 0.12),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        '2.000.000đ+',
                        style: TextStyle(
                          fontFamily: AppTheme.fontFamily,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: accent,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                budgetHeadline,
                style: TextStyle(
                  fontFamily: AppTheme.fontFamily,
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                  color: accent,
                ),
              ),
              const SizedBox(height: 6),
              Slider(
                value: _budgetVnd.clamp(30000, 2000000).toDouble(),
                min: 30000,
                max: 2000000,
                divisions: 197,
                label: budgetHeadline,
                onChanged: (value) {
                  setState(() {
                    _budgetVnd = ((value / 10000).round() * 10000)
                        .clamp(30000, 2000000);
                  });
                },
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    '30.000đ',
                    style: TextStyle(
                      fontFamily: AppTheme.fontFamily,
                      fontSize: 11.5,
                      color: AppTheme.textSecondaryOf(context),
                    ),
                  ),
                  Text(
                    '2.000.000đ+',
                    style: TextStyle(
                      fontFamily: AppTheme.fontFamily,
                      fontSize: 11.5,
                      color: AppTheme.textSecondaryOf(context),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final m in milestones)
                    ChoiceChip(
                      label: Text(m.label),
                      selected: _budgetVnd == m.amount ||
                          (m.amount == 2000000 && _budgetVnd >= 2000000),
                      onSelected: (_) => setState(() => _budgetVnd = m.amount),
                      labelStyle: TextStyle(
                        fontFamily: AppTheme.fontFamily,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: (_budgetVnd == m.amount ||
                                (m.amount == 2000000 && _budgetVnd >= 2000000))
                            ? Colors.white
                            : AppTheme.textPrimaryOf(context),
                      ),
                      selectedColor: accent,
                      backgroundColor: AppTheme.elevatedSurfaceOf(context),
                      side: BorderSide(color: AppTheme.borderColorOf(context)),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  'Ngân sách linh hoạt trên 2.000.000đ+',
                  style: TextStyle(
                    fontFamily: AppTheme.fontFamily,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.textPrimaryOf(context),
                  ),
                ),
                subtitle: Text(
                  'Mở rộng trần ngân sách lên 2.500.000đ cho thực đơn nhiều người hoặc hải sản/hữu cơ.',
                  style: TextStyle(
                    fontFamily: AppTheme.fontFamily,
                    fontSize: 12,
                    color: AppTheme.textSecondaryOf(context),
                  ),
                ),
                value: _budgetVnd > 2000000,
                onChanged: (enabled) {
                  setState(() {
                    _budgetVnd = enabled ? 2500000 : 2000000;
                  });
                },
              ),
            ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color.alphaBlend(
                  accent.withValues(alpha: isDark ? 0.18 : 0.08),
                  AppTheme.surfaceOf(context),
                ),
                AppTheme.surfaceOf(context),
              ],
            ),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: accent.withValues(alpha: 0.28)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.insights_rounded, size: 20, color: accent),
                  const SizedBox(width: 8),
                  Text(
                    'Tóm tắt kế hoạch dự kiến',
                    style: TextStyle(
                      fontFamily: AppTheme.fontFamily,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textPrimaryOf(context),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              _SummaryRow(
                label: 'Tổng số bữa dự kiến',
                value:
                    '${preview.totalPlannedMeals} bữa (${preview.selectedDays.length} ngày × ${preview.selectedMeals.length} bữa)',
              ),
              const SizedBox(height: 8),
              _SummaryRow(
                label: 'Hệ số khẩu phần',
                value:
                    '${_formatMultiplier(preview.servingMultiplier)}x (${preview.adults} NL${preview.children > 0 ? ' + ${preview.children} TE' : ''})',
              ),
              const SizedBox(height: 8),
              _SummaryRow(
                label: 'Ngân sách TB / bữa',
                value: formatVnd(preview.averageBudgetPerMealVnd),
                highlight: true,
              ),
              const SizedBox(height: 8),
              _SummaryRow(
                label: 'Ngân sách TB / người-bữa',
                value: formatVnd(preview.averageBudgetPerPersonMealVnd),
                highlight: true,
              ),
              const Divider(height: 22),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  _TinyMetaTag(label: 'Chế độ: ${dietLabel(_diet)}'),
                  _TinyMetaTag(label: '${_appliances.length} thiết bị bếp'),
                  _TinyMetaTag(label: '${_pantryIngredients.length} đồ sẵn có'),
                  if (_allergens.isNotEmpty)
                    _TinyMetaTag(
                      label: 'Tránh ${_allergens.length} dị ứng',
                      danger: true,
                    ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  IconData _shoppingIcon(String id) {
    switch (id) {
      case 'traditional_market':
        return Icons.storefront_rounded;
      case 'supermarket':
        return Icons.local_grocery_store_rounded;
      case 'convenience_store':
        return Icons.local_convenience_store_rounded;
      case 'organic_market':
      default:
        return Icons.eco_rounded;
    }
  }

  Color _shoppingAccent(String id) {
    switch (id) {
      case 'traditional_market':
        return AppTheme.primary;
      case 'supermarket':
        return AppTheme.blue;
      case 'convenience_store':
        return AppTheme.orange;
      case 'organic_market':
      default:
        return const Color(0xFF0D9488);
    }
  }

  IconData _mealIcon(String id) {
    switch (id) {
      case 'breakfast':
        return Icons.wb_sunny_rounded;
      case 'lunch':
        return Icons.lunch_dining_rounded;
      case 'dinner':
        return Icons.nights_stay_rounded;
      case 'snack':
      default:
        return Icons.coffee_rounded;
    }
  }

  Color _mealAccent(String id) {
    switch (id) {
      case 'breakfast':
        return AppTheme.orange;
      case 'lunch':
        return AppTheme.primary;
      case 'dinner':
        return AppTheme.purple;
      case 'snack':
      default:
        return AppTheme.blue;
    }
  }

  IconData _dietIcon(String id) {
    switch (id) {
      case 'eat_clean':
        return Icons.eco_rounded;
      case 'vegetarian':
        return Icons.spa_rounded;
      case 'vegan':
        return Icons.grass_rounded;
      case 'keto':
        return Icons.bolt_rounded;
      case 'low_carb':
        return Icons.grain_rounded;
      case 'mediterranean':
        return Icons.water_drop_rounded;
      case 'glp1':
        return Icons.health_and_safety_rounded;
      case 'none':
      default:
        return Icons.restaurant_menu_rounded;
    }
  }

  Color _dietAccent(String id) {
    switch (id) {
      case 'eat_clean':
      case 'vegan':
        return AppTheme.primary;
      case 'vegetarian':
        return const Color(0xFF0D9488);
      case 'keto':
        return AppTheme.orange;
      case 'low_carb':
        return AppTheme.blue;
      case 'mediterranean':
        return const Color(0xFF0284C7);
      case 'glp1':
        return AppTheme.purple;
      case 'none':
      default:
        return AppTheme.primaryDark;
    }
  }

  IconData _vibeIcon(String id) {
    switch (id) {
      case 'family':
        return Icons.home_rounded;
      case 'quick_easy':
        return Icons.timer_rounded;
      case 'fresh':
        return Icons.energy_savings_leaf_rounded;
      case 'budget':
        return Icons.savings_rounded;
      case 'high_protein':
        return Icons.fitness_center_rounded;
      case 'comfort':
      default:
        return Icons.soup_kitchen_rounded;
    }
  }

  Color _vibeAccent(String id) {
    switch (id) {
      case 'family':
        return AppTheme.orange;
      case 'quick_easy':
        return AppTheme.blue;
      case 'fresh':
        return AppTheme.primary;
      case 'budget':
        return const Color(0xFF0D9488);
      case 'high_protein':
        return AppTheme.purple;
      case 'comfort':
      default:
        return AppTheme.pink;
    }
  }

  IconData _allergenIcon(String id) {
    switch (id) {
      case 'seafood':
      case 'shellfish':
        return Icons.set_meal_rounded;
      case 'dairy':
        return Icons.local_drink_rounded;
      case 'egg':
        return Icons.egg_rounded;
      case 'gluten':
        return Icons.bakery_dining_rounded;
      case 'peanut':
      case 'soy':
      case 'sesame':
      default:
        return Icons.warning_amber_rounded;
    }
  }
}

// =============================================================================
// Các thành phần UI tái sử dụng nội bộ trong màn hình Wizard
// =============================================================================

class _StepScrollFrame extends StatelessWidget {
  const _StepScrollFrame({
    required this.icon,
    required this.accent,
    required this.title,
    required this.subtitle,
    required this.children,
  });

  final IconData icon;
  final Color accent;
  final String title;
  final String subtitle;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final isDark = AppTheme.isDark(context);

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: isDark ? 0.22 : 0.12),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, color: accent, size: 24),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontFamily: AppTheme.fontFamily,
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                        height: 1.25,
                        color: AppTheme.textPrimaryOf(context),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontFamily: AppTheme.fontFamily,
                        fontSize: 13.5,
                        height: 1.4,
                        color: AppTheme.textSecondaryOf(context),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          ...children,
        ],
      ),
    );
  }
}

class _SelectableOptionCard extends StatelessWidget {
  const _SelectableOptionCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.accent,
    required this.selected,
    required this.onTap,
    this.trailingBadge,
    this.isRadio = false,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final Color accent;
  final bool selected;
  final VoidCallback onTap;
  final String? trailingBadge;
  final bool isRadio;

  @override
  Widget build(BuildContext context) {
    final isDark = AppTheme.isDark(context);
    final baseSurface = selected
        ? AppTheme.elevatedSurfaceOf(context)
        : AppTheme.surfaceOf(context);

    final bgColor = selected
        ? Color.alphaBlend(
            accent.withValues(alpha: isDark ? 0.20 : 0.08),
            baseSurface,
          )
        : baseSurface;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOutCubic,
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: selected ? accent : AppTheme.borderColorOf(context),
          width: selected ? 2.0 : 1.1,
        ),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(17),
        child: InkWell(
          borderRadius: BorderRadius.circular(17),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: accent.withValues(
                      alpha: selected
                          ? (isDark ? 0.28 : 0.16)
                          : (isDark ? 0.14 : 0.09),
                    ),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, color: accent, size: 22),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              title,
                              style: TextStyle(
                                fontFamily: AppTheme.fontFamily,
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: AppTheme.textPrimaryOf(context),
                              ),
                            ),
                          ),
                          if (trailingBadge != null) ...[
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: accent.withValues(
                                  alpha: isDark ? 0.22 : 0.11,
                                ),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                trailingBadge!,
                                style: TextStyle(
                                  fontFamily: AppTheme.fontFamily,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: accent,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        subtitle,
                        style: TextStyle(
                          fontFamily: AppTheme.fontFamily,
                          fontSize: 12.5,
                          height: 1.35,
                          color: AppTheme.textSecondaryOf(context),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: selected ? accent : Colors.transparent,
                    border: Border.all(
                      color:
                          selected ? accent : AppTheme.borderColorOf(context),
                      width: 1.6,
                    ),
                  ),
                  child: selected
                      ? Icon(
                          isRadio ? Icons.circle : Icons.check_rounded,
                          size: isRadio ? 10 : 15,
                          color: Colors.white,
                        )
                      : null,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _InfoBannerCard extends StatelessWidget {
  const _InfoBannerCard({
    required this.icon,
    required this.accent,
    required this.title,
    required this.body,
  });

  final IconData icon;
  final Color accent;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final isDark = AppTheme.isDark(context);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Color.alphaBlend(
          accent.withValues(alpha: isDark ? 0.16 : 0.08),
          AppTheme.surfaceOf(context),
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: accent.withValues(alpha: 0.25)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: accent, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontFamily: AppTheme.fontFamily,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.textPrimaryOf(context),
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  body,
                  style: TextStyle(
                    fontFamily: AppTheme.fontFamily,
                    fontSize: 12.5,
                    height: 1.4,
                    color: AppTheme.textSecondaryOf(context),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StepperPersonCard extends StatelessWidget {
  const _StepperPersonCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.accent,
    required this.value,
    required this.minValue,
    required this.maxValue,
    required this.onChanged,
    this.minusKey,
    this.plusKey,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final Color accent;
  final int value;
  final int minValue;
  final int maxValue;
  final ValueChanged<int> onChanged;
  final Key? minusKey;
  final Key? plusKey;

  @override
  Widget build(BuildContext context) {
    final isDark = AppTheme.isDark(context);
    final canDecrement = value > minValue;
    final canIncrement = value < maxValue;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      decoration: BoxDecoration(
        color: AppTheme.surfaceOf(context),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppTheme.borderColorOf(context)),
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: isDark ? 0.20 : 0.11),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, color: accent, size: 24),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontFamily: AppTheme.fontFamily,
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.textPrimaryOf(context),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontFamily: AppTheme.fontFamily,
                    fontSize: 12,
                    color: AppTheme.textSecondaryOf(context),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          _CircleStepButton(
            key: minusKey,
            icon: Icons.remove_rounded,
            enabled: canDecrement,
            accent: accent,
            onTap: canDecrement ? () => onChanged(value - 1) : null,
          ),
          SizedBox(
            width: 38,
            child: Text(
              '$value',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: AppTheme.fontFamily,
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: AppTheme.textPrimaryOf(context),
              ),
            ),
          ),
          _CircleStepButton(
            key: plusKey,
            icon: Icons.add_rounded,
            enabled: canIncrement,
            accent: accent,
            onTap: canIncrement ? () => onChanged(value + 1) : null,
          ),
        ],
      ),
    );
  }
}

class _CircleStepButton extends StatelessWidget {
  const _CircleStepButton({
    super.key,
    required this.icon,
    required this.enabled,
    required this.accent,
    required this.onTap,
  });

  final IconData icon;
  final bool enabled;
  final Color accent;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = AppTheme.isDark(context);
    return Material(
      color: enabled
          ? accent.withValues(alpha: isDark ? 0.24 : 0.12)
          : AppTheme.elevatedSurfaceOf(context),
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: Container(
          width: 36,
          height: 36,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
              color: enabled
                  ? accent.withValues(alpha: 0.45)
                  : AppTheme.borderColorOf(context),
            ),
          ),
          child: Icon(
            icon,
            size: 19,
            color: enabled
                ? accent
                : AppTheme.textSecondaryOf(context).withValues(alpha: 0.45),
          ),
        ),
      ),
    );
  }
}

class _QuickPresetChip extends StatelessWidget {
  const _QuickPresetChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onTap(),
      selectedColor: accent,
      backgroundColor: AppTheme.surfaceOf(context),
      side: BorderSide(
        color: selected ? accent : AppTheme.borderColorOf(context),
      ),
      labelStyle: TextStyle(
        fontFamily: AppTheme.fontFamily,
        fontSize: 12.5,
        fontWeight: FontWeight.w600,
        color: selected ? Colors.white : AppTheme.textPrimaryOf(context),
      ),
    );
  }
}

class _DaySelectTile extends StatelessWidget {
  const _DaySelectTile({
    required this.shortLabel,
    required this.fullLabel,
    required this.selected,
    required this.onTap,
  });

  final String shortLabel;
  final String fullLabel;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = AppTheme.isDark(context);
    final accent = Theme.of(context).colorScheme.primary;

    return Semantics(
      button: true,
      selected: selected,
      label: fullLabel,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        decoration: BoxDecoration(
          color: selected
              ? Color.alphaBlend(
                  accent.withValues(alpha: isDark ? 0.28 : 0.13),
                  AppTheme.elevatedSurfaceOf(context),
                )
              : AppTheme.surfaceOf(context),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? accent : AppTheme.borderColorOf(context),
            width: selected ? 2.0 : 1.1,
          ),
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(13),
          child: InkWell(
            borderRadius: BorderRadius.circular(13),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    shortLabel,
                    style: TextStyle(
                      fontFamily: AppTheme.fontFamily,
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color:
                          selected ? accent : AppTheme.textPrimaryOf(context),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Icon(
                    selected
                        ? Icons.check_circle_rounded
                        : Icons.radio_button_unchecked_rounded,
                    size: 16,
                    color: selected
                        ? accent
                        : AppTheme.textSecondaryOf(context)
                            .withValues(alpha: 0.45),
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

class _SearchableGroupedIngredients extends StatelessWidget {
  const _SearchableGroupedIngredients({
    required this.options,
    required this.selectedIds,
    required this.groupOrder,
    required this.searchController,
    required this.query,
    required this.searchHint,
    required this.selectedBadgeText,
    required this.accent,
    required this.showSubtitleInChips,
    required this.onQueryChanged,
    required this.onClearAll,
    required this.onToggle,
  });

  final List<OptionMeta> options;
  final Set<String> selectedIds;
  final List<String> groupOrder;
  final TextEditingController searchController;
  final String query;
  final String searchHint;
  final String selectedBadgeText;
  final Color accent;
  final bool showSubtitleInChips;
  final ValueChanged<String> onQueryChanged;
  final VoidCallback onClearAll;
  final ValueChanged<String> onToggle;

  @override
  Widget build(BuildContext context) {
    final isDark = AppTheme.isDark(context);
    final foldedQuery = foldVietnamese(query.trim());
    final filtered = foldedQuery.isEmpty
        ? options
        : options.where((o) {
            final labelMatch = foldVietnamese(o.label).contains(foldedQuery);
            final subMatch = foldVietnamese(o.subtitle).contains(foldedQuery);
            final idMatch = foldVietnamese(o.id).contains(foldedQuery);
            return labelMatch || subMatch || idMatch;
          }).toList();

    final grouped = <String, List<OptionMeta>>{};
    for (final group in groupOrder) {
      grouped[group] = [];
    }
    for (final option in filtered) {
      final groupKey =
          option.group.isEmpty ? 'Khác' : option.group;
      grouped.putIfAbsent(groupKey, () => []).add(option);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          controller: searchController,
          onChanged: onQueryChanged,
          decoration: InputDecoration(
            hintText: searchHint,
            prefixIcon: const Icon(Icons.search_rounded),
            suffixIcon: query.isNotEmpty
                ? IconButton(
                    tooltip: 'Xóa tìm kiếm',
                    onPressed: () {
                      searchController.clear();
                      onQueryChanged('');
                    },
                    icon: const Icon(Icons.close_rounded),
                  )
                : null,
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: accent.withValues(alpha: isDark ? 0.22 : 0.11),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                selectedBadgeText,
                style: TextStyle(
                  fontFamily: AppTheme.fontFamily,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: accent,
                ),
              ),
            ),
            const Spacer(),
            if (selectedIds.isNotEmpty)
              TextButton.icon(
                onPressed: onClearAll,
                icon: const Icon(Icons.clear_all_rounded, size: 17),
                label: const Text(
                  'Xóa chọn',
                  style: TextStyle(
                    fontFamily: AppTheme.fontFamily,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
          ],
        ),
        if (filtered.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 28),
            child: Center(
              child: Text(
                'Không tìm thấy nguyên liệu phù hợp với "$query".',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: AppTheme.fontFamily,
                  fontSize: 13.5,
                  color: AppTheme.textSecondaryOf(context),
                ),
              ),
            ),
          )
        else
          for (final entry in grouped.entries)
            if (entry.value.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(
                entry.key,
                style: TextStyle(
                  fontFamily: AppTheme.fontFamily,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.textPrimaryOf(context),
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final option in entry.value)
                    _IngredientTogglePill(
                      option: option,
                      selected: selectedIds.contains(option.id),
                      accent: accent,
                      showSubtitle: showSubtitleInChips,
                      onTap: () => onToggle(option.id),
                    ),
                ],
              ),
            ],
      ],
    );
  }
}

class _IngredientTogglePill extends StatelessWidget {
  const _IngredientTogglePill({
    required this.option,
    required this.selected,
    required this.accent,
    required this.showSubtitle,
    required this.onTap,
  });

  final OptionMeta option;
  final bool selected;
  final Color accent;
  final bool showSubtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = AppTheme.isDark(context);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: EdgeInsets.symmetric(
            horizontal: 12,
            vertical: showSubtitle ? 8 : 7,
          ),
          decoration: BoxDecoration(
            color: selected
                ? Color.alphaBlend(
                    accent.withValues(alpha: isDark ? 0.26 : 0.12),
                    AppTheme.elevatedSurfaceOf(context),
                  )
                : AppTheme.surfaceOf(context),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected ? accent : AppTheme.borderColorOf(context),
              width: selected ? 1.8 : 1.0,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                selected
                    ? Icons.check_circle_rounded
                    : Icons.add_circle_outline_rounded,
                size: 16,
                color: selected
                    ? accent
                    : AppTheme.textSecondaryOf(context),
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      option.label,
                      style: TextStyle(
                        fontFamily: AppTheme.fontFamily,
                        fontSize: 13,
                        fontWeight:
                            selected ? FontWeight.w700 : FontWeight.w600,
                        color: selected
                            ? (isDark ? Colors.white : accent)
                            : AppTheme.textPrimaryOf(context),
                      ),
                    ),
                    if (showSubtitle && option.subtitle.isNotEmpty)
                      Text(
                        option.subtitle,
                        style: TextStyle(
                          fontFamily: AppTheme.fontFamily,
                          fontSize: 10.5,
                          color: AppTheme.textSecondaryOf(context),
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

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({
    required this.label,
    required this.value,
    this.highlight = false,
  });

  final String label;
  final String value;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              fontFamily: AppTheme.fontFamily,
              fontSize: 13,
              color: AppTheme.textSecondaryOf(context),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: TextStyle(
              fontFamily: AppTheme.fontFamily,
              fontSize: highlight ? 14.5 : 13.5,
              fontWeight: FontWeight.w700,
              color: highlight ? accent : AppTheme.textPrimaryOf(context),
            ),
          ),
        ),
      ],
    );
  }
}

class _TinyMetaTag extends StatelessWidget {
  const _TinyMetaTag({
    required this.label,
    this.danger = false,
  });

  final String label;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final isDark = AppTheme.isDark(context);
    final color = danger
        ? AppTheme.danger
        : Theme.of(context).colorScheme.primary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: isDark ? 0.18 : 0.09),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontFamily: AppTheme.fontFamily,
          fontSize: 11.5,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }
}
