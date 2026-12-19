import 'package:flutter/material.dart';

import '../../../data/app_scope.dart';
import '../../../data/auth_scope.dart';
import '../../../data/nutrition_repository.dart';
import '../../../services/audio_service.dart';
import '../../../services/cross_module_intelligence.dart';
import '../../../theme/app_theme.dart';
import '../models/generated_meal_plan.dart';
import '../models/meal_planner_constants.dart';
import '../models/meal_planner_profile.dart';
import '../models/smart_recipe.dart';
import '../services/smart_meal_planner_engine.dart';
import '../services/smart_recipe_source.dart';
import '../services/grocery_export.dart';
import '../widgets/recipe_detail_sheet.dart';
import 'meal_planner_wizard_screen.dart';

/// Màn hình hiển thị kết quả **Thực đơn đề xuất** và **Danh sách đi chợ thông minh**.
class MealPlanResultScreen extends StatefulWidget {
  const MealPlanResultScreen({
    super.key,
    this.initialPlan,
    this.initialProfile,
  });

  final GeneratedMealPlan? initialPlan;
  final MealPlannerProfile? initialProfile;

  @override
  State<MealPlanResultScreen> createState() => _MealPlanResultScreenState();
}

class _MealPlanResultScreenState extends State<MealPlanResultScreen> {
  bool _initialized = false;
  bool _isLoading = true;
  String? _errorMessage;

  MealPlannerProfile? _profile;
  GeneratedMealPlan? _plan;
  List<SmartRecipe> _catalog = const [];
  Set<String> _checkedKeys = <String>{};
  int? _selectedDayFilter;

  String? get _currentUserId => context
      .getInheritedWidgetOfExactType<AuthScope>()
      ?.notifier
      ?.currentUser
      ?.id;

  NutritionRepository? get _nutritionRepo =>
      context.getInheritedWidgetOfExactType<AppScope>()?.notifier?.nutrition;

  HolisticProfileSnapshot? _resolveHolisticSnapshot() {
    final appData =
        context.getInheritedWidgetOfExactType<AppScope>()?.notifier;
    if (appData == null) return null;
    final user =
        context.getInheritedWidgetOfExactType<AuthScope>()?.notifier?.currentUser;
    return CrossModuleIntelligenceEngine.fromScope(
      user: user,
      appData: appData,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    _initialized = true;
    _initializeState();
  }

  void _initializeState() {
    final userId = _currentUserId;
    final nutrition = _nutritionRepo;
    if (nutrition != null) {
      _checkedKeys = Set<String>.from(
        nutrition.loadMealPlannerGroceryChecked(userId: userId),
      );
    }

    if (widget.initialPlan != null) {
      _plan = widget.initialPlan;
      _profile = widget.initialProfile ?? widget.initialPlan!.profile;
      _isLoading = false;
      _warmCatalogSilently();
      return;
    }

    _profile =
        widget.initialProfile ??
        nutrition?.loadMealPlannerProfile(userId: userId);

    if (_profile == null) {
      _isLoading = false;
      return;
    }

    _loadCatalogAndGenerate();
  }

  Future<void> _warmCatalogSilently() async {
    try {
      final recipes = await SmartRecipeSource.instance.load();
      if (!mounted) return;
      setState(() => _catalog = recipes);
    } catch (_) {
      // Bỏ qua nếu đang chạy test widget không nạp asset bundle; sẽ thử lại khi cần đổi món.
    }
  }

  Future<void> _loadCatalogAndGenerate() async {
    final profile = _profile;
    if (profile == null) {
      setState(() => _isLoading = false);
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final recipes = _catalog.isNotEmpty
          ? _catalog
          : await SmartRecipeSource.instance.load();
      final holistic = _resolveHolisticSnapshot();
      final plan = SmartMealPlannerEngine.generate(
        catalog: recipes,
        profile: profile,
        holistic: holistic,
      );
      if (!mounted) return;
      setState(() {
        _catalog = recipes;
        _plan = plan;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Không thể tạo thực đơn lúc này: $e';
        _isLoading = false;
      });
    }
  }

  void _openEditWizard({int initialStep = 0}) {
    AudioService().playTap();
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => MealPlannerWizardScreen(
          initialProfile: _profile,
          initialStep: initialStep,
        ),
      ),
    );
  }

  Future<void> _logMealToToday(PlannedMealSlot slot) async {
    final auth = context.getInheritedWidgetOfExactType<AuthScope>()?.notifier;
    final app = context.getInheritedWidgetOfExactType<AppScope>()?.notifier;
    final user = auth?.currentUser;
    if (user == null || app == null) {
      _showNotice(
        'Vui lòng đăng nhập tài khoản để ghi món vào Nhật ký dinh dưỡng.',
      );
      return;
    }

    final nutrition = app.nutrition;
    await nutrition.addFood(
      userId: user.id,
      food: slot.recipe.toFoodItem(),
      slot: slot.mealSlot,
      calorieGoal: nutrition.summary.calorieGoal,
    );
    AudioService().playSuccess();
    if (!mounted) return;
    _showNotice(
      'Đã ghi "${slot.recipe.name}" vào ${slot.mealSlot.label} hôm nay '
      '(+${slot.recipe.caloriesPerServing} kcal)',
    );
  }

  Future<void> _openSwapMealSheet(PlannedMealSlot slot) async {
    final currentPlan = _plan;
    if (currentPlan == null) return;

    List<SmartRecipe> catalog = _catalog;
    if (catalog.isEmpty) {
      try {
        catalog = await SmartRecipeSource.instance.load();
        if (mounted) {
          setState(() => _catalog = catalog);
        }
      } catch (_) {
        if (!mounted) return;
        _showNotice('Không thể tải danh sách món thay thế lúc này.');
        return;
      }
    }

    if (!mounted) return;
    final holistic = _resolveHolisticSnapshot();
    final alternatives = SmartMealPlannerEngine.alternativesFor(
      catalog: catalog,
      currentPlan: currentPlan,
      dayOfWeek: slot.dayOfWeek,
      mealType: slot.mealType,
      limit: 10,
      holistic: holistic,
    );

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        final surface = AppTheme.surfaceOf(sheetContext);
        final elevated = AppTheme.elevatedSurfaceOf(sheetContext);
        final textPrimary = AppTheme.textPrimaryOf(sheetContext);
        final textSecondary = AppTheme.textSecondaryOf(sheetContext);
        final borderColor = AppTheme.borderColorOf(sheetContext);
        final profile = currentPlan.profile;

        return DraggableScrollableSheet(
          initialChildSize: 0.72,
          minChildSize: 0.45,
          maxChildSize: 0.92,
          expand: false,
          builder: (_, scrollController) {
            return Container(
              decoration: BoxDecoration(
                color: surface,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(24),
                ),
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
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 6, 20, 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Đổi món cho ${slot.mealSlot.label} · ${kFullDayLabels[slot.dayOfWeek] ?? ''}',
                          style: TextStyle(
                            fontSize: 16.5,
                            fontWeight: FontWeight.w800,
                            color: textPrimary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Các món dưới đây đều đã qua bộ lọc dị ứng, chế độ ăn và thiết bị bếp của bạn.',
                          style: TextStyle(
                            fontSize: 12.5,
                            color: textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Divider(height: 1, color: borderColor),
                  Expanded(
                    child: alternatives.isEmpty
                        ? Center(
                            child: Padding(
                              padding: const EdgeInsets.all(24),
                              child: Text(
                                'Chưa tìm thấy món thay thế khác phù hợp toàn bộ bộ lọc hiện tại.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 13.5,
                                  color: textSecondary,
                                ),
                              ),
                            ),
                          )
                        : ListView.separated(
                            controller: scrollController,
                            padding: const EdgeInsets.all(16),
                            itemCount: alternatives.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 10),
                            itemBuilder: (_, index) {
                              final alt = alternatives[index];
                              final netCost = alt.netShoppingCostForProfile(
                                profile,
                              );
                              final pantryMatches = alt.matchedPantryTags(
                                profile.pantryIngredients,
                              );
                              return Material(
                                color: elevated,
                                borderRadius: BorderRadius.circular(16),
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(16),
                                  onTap: () {
                                    Navigator.of(sheetContext).pop();
                                    setState(() {
                                      _plan =
                                          SmartMealPlannerEngine.replaceMeal(
                                            plan: _plan!,
                                            dayOfWeek: slot.dayOfWeek,
                                            mealType: slot.mealType,
                                            newRecipe: alt,
                                            holistic: holistic,
                                          );
                                    });
                                    AudioService().playTap();
                                    _showNotice(
                                      'Đã đổi sang "${alt.name}" và cập nhật bảng đi chợ.',
                                    );
                                  },
                                  child: Container(
                                    padding: const EdgeInsets.all(14),
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(16),
                                      border: Border.all(color: borderColor),
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Expanded(
                                              child: Text(
                                                alt.name,
                                                style: TextStyle(
                                                  fontSize: 14.5,
                                                  fontWeight: FontWeight.w800,
                                                  color: textPrimary,
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            Text(
                                              formatVnd(netCost),
                                              style: const TextStyle(
                                                fontSize: 13.5,
                                                fontWeight: FontWeight.w800,
                                                color: AppTheme.primary,
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 6),
                                        Wrap(
                                          spacing: 8,
                                          runSpacing: 4,
                                          children: [
                                            _MiniTag(
                                              label: '${alt.totalMinutes} phút',
                                              color: textSecondary,
                                            ),
                                            _MiniTag(
                                              label:
                                                  '${alt.caloriesPerServing} kcal',
                                              color: AppTheme.primary,
                                            ),
                                            _MiniTag(
                                              label: alt.requiredAppliances
                                                  .map(applianceLabel)
                                                  .join(', '),
                                              color: textSecondary,
                                            ),
                                            if (pantryMatches.isNotEmpty)
                                              _MiniTag(
                                                label:
                                                    'Tận dụng ${pantryMatches.length} nguyên liệu sẵn có',
                                                color: AppTheme.primary,
                                              ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _toggleGroceryChecked(String key, bool checked) async {
    setState(() {
      if (checked) {
        _checkedKeys.add(key);
      } else {
        _checkedKeys.remove(key);
      }
    });
    final nutrition = _nutritionRepo;
    if (nutrition != null) {
      await nutrition.saveMealPlannerGroceryChecked(
        _checkedKeys,
        userId: _currentUserId,
      );
    }
  }

  Future<void> _clearAllChecked() async {
    setState(() => _checkedKeys.clear());
    final nutrition = _nutritionRepo;
    if (nutrition != null) {
      await nutrition.saveMealPlannerGroceryChecked(
        _checkedKeys,
        userId: _currentUserId,
      );
    }
  }

  void _showNotice(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 4),
          content: Text(text),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final bg = AppTheme.backgroundOf(context);
    final textPrimary = AppTheme.textPrimaryOf(context);
    final textSecondary = AppTheme.textSecondaryOf(context);

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        backgroundColor: bg,
        appBar: AppBar(
          backgroundColor: bg,
          foregroundColor: textPrimary,
          surfaceTintColor: Colors.transparent,
          titleSpacing: 4,
          title: Text(
            'Thực đơn thông minh',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: AppTheme.fontFamily,
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: textPrimary,
            ),
          ),
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: TextButton.icon(
                onPressed: () => _openEditWizard(),
                style: TextButton.styleFrom(
                  foregroundColor: AppTheme.primary,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                icon: const Icon(Icons.tune_rounded, size: 17),
                label: const Text(
                  'Chỉnh sửa sở thích',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ],
          bottom: TabBar(
            labelColor: AppTheme.primary,
            unselectedLabelColor: textSecondary,
            indicatorColor: AppTheme.primary,
            dividerColor: AppTheme.borderColorOf(context),
            indicatorWeight: 3,
            labelStyle: const TextStyle(
              fontFamily: AppTheme.fontFamily,
              fontSize: 13,
              fontWeight: FontWeight.w800,
            ),
            unselectedLabelStyle: const TextStyle(
              fontFamily: AppTheme.fontFamily,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
            tabs: const [
              Tab(text: 'Thực đơn đề xuất'),
              Tab(text: 'Danh sách đi chợ thông minh'),
            ],
          ),
        ),
        body: _buildBody(textPrimary, textSecondary),
      ),
    );
  }

  Widget _buildBody(Color textPrimary, Color textSecondary) {
    if (_isLoading) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(color: AppTheme.primary),
            SizedBox(height: 14),
            Text(
              'Đang tối ưu thực đơn & bảng đi chợ...',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
            ),
          ],
        ),
      );
    }

    if (_errorMessage != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.error_outline_rounded,
                size: 46,
                color: AppTheme.danger,
              ),
              const SizedBox(height: 12),
              Text(
                _errorMessage!,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 14, color: textPrimary),
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: _loadCatalogAndGenerate,
                style: FilledButton.styleFrom(
                  backgroundColor: AppTheme.primary,
                  foregroundColor: Colors.white,
                ),
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Thử lại'),
              ),
            ],
          ),
        ),
      );
    }

    final plan = _plan;
    if (plan == null) {
      return Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: AppTheme.surfaceOf(context),
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: AppTheme.borderColorOf(context)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.restaurant_menu_rounded,
                    size: 46,
                    color: AppTheme.primary,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Chưa có thực đơn nào được tạo',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: textPrimary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Hoàn thành khảo sát 8 bước để hệ thống xếp thực đơn cá nhân hóa và bảng đi chợ tự động.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 13.5, color: textSecondary),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: () => _openEditWizard(),
                      style: FilledButton.styleFrom(
                        backgroundColor: AppTheme.primary,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      icon: const Icon(Icons.auto_awesome_rounded),
                      label: const Text('Lập thực đơn thông minh'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 880),
        child: TabBarView(
          children: [_buildMealPlanTab(plan), _buildGroceryTab(plan)],
        ),
      ),
    );
  }

  Widget _buildMealPlanTab(GeneratedMealPlan plan) {
    final profile = plan.profile;
    final availableDays = plan.days.map((d) => d.dayOfWeek).toSet();
    final activeDayFilter =
        (_selectedDayFilter != null &&
            availableDays.contains(_selectedDayFilter))
        ? _selectedDayFilter
        : null;
    final visibleDays = activeDayFilter == null
        ? plan.days
        : plan.days.where((d) => d.dayOfWeek == activeDayFilter).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
      children: [
        _OverviewSummaryCard(plan: plan),
        if (plan.holisticHighlights.isNotEmpty) ...[
          const SizedBox(height: 12),
          _HolisticTailoringBanner(highlights: plan.holisticHighlights),
        ],
        const SizedBox(height: 12),
        _SavingsCard(plan: plan),
        if (plan.relaxationNotices.isNotEmpty) ...[
          const SizedBox(height: 12),
          _RelaxationBanner(notices: plan.relaxationNotices),
        ],
        if (plan.days.isNotEmpty) ...[
          const SizedBox(height: 14),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: const Text('Tất cả các ngày'),
                    selected: activeDayFilter == null,
                    selectedColor: AppTheme.primary,
                    checkmarkColor: Colors.white,
                    labelStyle: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: activeDayFilter == null
                          ? Colors.white
                          : AppTheme.textPrimaryOf(context),
                    ),
                    onSelected: (_) =>
                        setState(() => _selectedDayFilter = null),
                  ),
                ),
                for (final day in plan.days)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(day.shortDayLabel),
                      selected: activeDayFilter == day.dayOfWeek,
                      selectedColor: AppTheme.primary,
                      checkmarkColor: Colors.white,
                      labelStyle: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: activeDayFilter == day.dayOfWeek
                            ? Colors.white
                            : AppTheme.textPrimaryOf(context),
                      ),
                      onSelected: (_) =>
                          setState(() => _selectedDayFilter = day.dayOfWeek),
                    ),
                  ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 14),
        for (final day in visibleDays) ...[
          _DayHeaderRow(day: day),
          const SizedBox(height: 8),
          if (day.meals.isEmpty)
            _EmptyDayNoticeCard(
              onEditFilters: () => _openEditWizard(initialStep: 4),
            )
          else
            for (final slot in day.meals)
              _PlannedMealCard(
                slot: slot,
                profile: profile,
                onTap: () => showSmartRecipeDetailSheet(
                  context,
                  slot: slot,
                  profile: profile,
                  onLogToday: () => _logMealToToday(slot),
                  onSwap: () => _openSwapMealSheet(slot),
                ),
                onSwap: () => _openSwapMealSheet(slot),
                onLogToday: () => _logMealToToday(slot),
              ),
          const SizedBox(height: 10),
        ],
      ],
    );
  }

  Widget _buildGroceryTab(GeneratedMealPlan plan) {
    final profile = plan.profile;
    final surface = AppTheme.surfaceOf(context);
    final elevated = AppTheme.elevatedSurfaceOf(context);
    final textPrimary = AppTheme.textPrimaryOf(context);
    final textSecondary = AppTheme.textSecondaryOf(context);
    final borderColor = AppTheme.borderColorOf(context);

    final checkedVisibleCount = plan.toBuyItems
        .where((item) => _checkedKeys.contains(item.key))
        .length;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
      children: [
        _GroceryCostBanner(plan: plan),
        if (plan.toBuyItems.isNotEmpty) ...[
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            children: [
              for (final asFile in [false, true])
                Builder(
                  builder: (ctx) => OutlinedButton.icon(
                    onPressed: () => GroceryExport(
                      plan,
                      _checkedKeys,
                    ).share(ctx, asFile: asFile),
                    icon: Icon(
                      asFile
                          ? Icons.file_download_outlined
                          : Icons.share_outlined,
                    ),
                    label: Text(asFile ? 'Xuất CSV' : 'Chia sẻ'),
                  ),
                ),
            ],
          ),
        ],
        const SizedBox(height: 16),
        Row(
          children: [
            const Icon(
              Icons.shopping_cart_checkout_rounded,
              size: 19,
              color: AppTheme.primary,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Cần mua thêm (${plan.toBuyItems.length})',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: textPrimary,
                ),
              ),
            ),
            if (checkedVisibleCount > 0)
              TextButton(
                onPressed: _clearAllChecked,
                style: TextButton.styleFrom(
                  foregroundColor: AppTheme.primary,
                  visualDensity: VisualDensity.compact,
                ),
                child: Text('Bỏ tick ($checkedVisibleCount)'),
              ),
          ],
        ),
        const SizedBox(height: 8),
        if (plan.toBuyItems.isEmpty)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: borderColor),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.celebration_rounded,
                  color: AppTheme.primary,
                  size: 22,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Tuyệt vời! Bạn đã có đủ nguyên liệu trong bếp cho thực đơn này.',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: textPrimary,
                    ),
                  ),
                ),
              ],
            ),
          )
        else
          Material(
            color: surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
              side: BorderSide(color: borderColor),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                for (var i = 0; i < plan.toBuyItems.length; i++) ...[
                  _ToBuyTile(
                    item: plan.toBuyItems[i],
                    checked: _checkedKeys.contains(plan.toBuyItems[i].key),
                    onChanged: (val) => _toggleGroceryChecked(
                      plan.toBuyItems[i].key,
                      val ?? false,
                    ),
                  ),
                  if (i < plan.toBuyItems.length - 1)
                    Divider(height: 1, color: borderColor),
                ],
              ],
            ),
          ),
        const SizedBox(height: 20),
        Row(
          children: [
            const Icon(
              Icons.kitchen_rounded,
              size: 19,
              color: AppTheme.primary,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Đã có trong bếp (${plan.pantryUsedItems.length})',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: textPrimary,
                ),
              ),
            ),
            if (plan.savedByPantryVnd > 0)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: AppTheme.tintOf(
                    context,
                    AppTheme.lightGreen,
                    AppTheme.primary,
                  ),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  'Tiết kiệm ${formatVnd(plan.savedByPantryVnd)}',
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.primary,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        if (plan.pantryUsedItems.isEmpty)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: elevated,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: borderColor),
            ),
            child: Text(
              profile.pantryIngredients.isEmpty
                  ? 'Bạn chưa chọn nguyên liệu sẵn có ở Bước 11. Thêm nguyên liệu sẵn có để hệ thống ưu tiên và trừ chi phí tự động.'
                  : 'Thực đơn hiện tại chưa dùng tới nguyên liệu đã đánh dấu sẵn.',
              style: TextStyle(fontSize: 13, color: textSecondary),
            ),
          )
        else
          Container(
            decoration: BoxDecoration(
              color: surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: borderColor),
            ),
            child: Column(
              children: [
                for (var i = 0; i < plan.pantryUsedItems.length; i++) ...[
                  _PantryUsedTile(item: plan.pantryUsedItems[i]),
                  if (i < plan.pantryUsedItems.length - 1)
                    Divider(height: 1, color: borderColor),
                ],
              ],
            ),
          ),
      ],
    );
  }
}

class _OverviewSummaryCard extends StatelessWidget {
  const _OverviewSummaryCard({required this.plan});

  final GeneratedMealPlan plan;

  @override
  Widget build(BuildContext context) {
    final profile = plan.profile;
    final surface = AppTheme.surfaceOf(context);
    final textPrimary = AppTheme.textPrimaryOf(context);
    final textSecondary = AppTheme.textSecondaryOf(context);
    final borderColor = AppTheme.borderColorOf(context);

    final budgetRatio = profile.budgetVnd > 0
        ? (plan.totalNetShoppingCostVnd / profile.budgetVnd).clamp(0.0, 1.0)
        : 0.0;
    final overBudget =
        profile.budgetVnd > 0 &&
        plan.totalNetShoppingCostVnd > profile.budgetVnd;
    final barColor = overBudget ? AppTheme.orange : AppTheme.primary;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: borderColor),
        boxShadow: AppTheme.softShadow(opacity: 0.05, blur: 14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              _MiniBadge(
                icon: Icons.people_alt_rounded,
                label:
                    '${profile.adults} người lớn${profile.children > 0 ? ' · ${profile.children} trẻ em' : ''}',
                accent: AppTheme.primary,
                lightTint: AppTheme.lightGreen,
              ),
              _MiniBadge(
                icon: Icons.spa_rounded,
                label: dietLabel(profile.diet),
                accent: AppTheme.blue,
                lightTint: AppTheme.lightBlue,
              ),
              _MiniBadge(
                icon: Icons.calendar_today_rounded,
                label: '${plan.totalPlannedSlots} bữa',
                accent: AppTheme.purple,
                lightTint: AppTheme.lightPurple,
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Tổng chi phí ước tính',
                      style: TextStyle(fontSize: 12, color: textSecondary),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      formatVnd(plan.totalNetShoppingCostVnd),
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: barColor,
                      ),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    'Ngân sách mục tiêu',
                    style: TextStyle(fontSize: 12, color: textSecondary),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    formatVnd(profile.budgetVnd),
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: textPrimary,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: budgetRatio,
              minHeight: 7,
              backgroundColor: barColor.withValues(alpha: 0.16),
              valueColor: AlwaysStoppedAnimation<Color>(barColor),
            ),
          ),
          if (plan.savedByPantryVnd > 0) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                const Icon(
                  Icons.savings_rounded,
                  size: 16,
                  color: AppTheme.primary,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Tiết kiệm ${formatVnd(plan.savedByPantryVnd)} nhờ nguyên liệu sẵn có trong bếp',
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.primary,
                    ),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 12),
          Divider(height: 1, color: borderColor),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _MetricBlock(
                  icon: Icons.local_fire_department_rounded,
                  accent: AppTheme.orange,
                  title: '${plan.averageDailyCaloriesPerAdult} kcal/ngày',
                  subtitle: profile.hasCalorieGoal
                      ? 'Mục tiêu: ${profile.dailyCalorieTarget} kcal/ngày'
                      : 'Trung bình mỗi người lớn',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _MetricBlock(
                  icon: Icons.kitchen_rounded,
                  accent: AppTheme.primary,
                  title:
                      '${plan.distinctPantryIngredientsUsed} nguyên liệu sẵn có',
                  subtitle: 'Tận dụng từ tủ lạnh',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MetricBlock extends StatelessWidget {
  const _MetricBlock({
    required this.icon,
    required this.accent,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final Color accent;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppTheme.elevatedSurfaceOf(context),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.borderColorOf(context)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: accent),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.textPrimaryOf(context),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: 11.5,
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

class _HolisticTailoringBanner extends StatelessWidget {
  const _HolisticTailoringBanner({required this.highlights});

  final List<String> highlights;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.tintOf(
          context,
          AppTheme.lightGreen,
          AppTheme.primary,
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: AppTheme.primary.withValues(alpha: 0.35),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.auto_awesome_rounded,
            color: AppTheme.primary,
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Cá nhân hóa theo Sức khỏe & Tập luyện hôm nay',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.textPrimaryOf(context),
                  ),
                ),
                const SizedBox(height: 4),
                for (var i = 0; i < highlights.length; i++)
                  Padding(
                    padding: EdgeInsets.only(
                      bottom: i == highlights.length - 1 ? 0 : 4,
                    ),
                    child: Text(
                      '• ${highlights[i]}',
                      style: TextStyle(
                        fontSize: 12.5,
                        height: 1.4,
                        color: AppTheme.textPrimaryOf(context),
                      ),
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

class _RelaxationBanner extends StatelessWidget {
  const _RelaxationBanner({required this.notices});

  final List<String> notices;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.tintOf(context, AppTheme.lightOrange, AppTheme.orange),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.orange.withValues(alpha: 0.45)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.info_outline_rounded,
            color: AppTheme.orange,
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Lưu ý tự động cân đối thực đơn',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.textPrimaryOf(context),
                  ),
                ),
                const SizedBox(height: 4),
                for (var i = 0; i < notices.length; i++)
                  Padding(
                    padding: EdgeInsets.only(
                      bottom: i == notices.length - 1 ? 0 : 4,
                    ),
                    child: Text(
                      '• ${notices[i]}',
                      style: TextStyle(
                        fontSize: 12.5,
                        height: 1.4,
                        color: AppTheme.textPrimaryOf(context),
                      ),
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

class _DayHeaderRow extends StatelessWidget {
  const _DayHeaderRow({required this.day});

  final PlannedDayMeals day;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            day.fullDayLabel,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: AppTheme.textPrimaryOf(context),
            ),
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: AppTheme.tintOf(
              context,
              AppTheme.lightGreen,
              AppTheme.primary,
            ),
            borderRadius: BorderRadius.circular(999),
          ),
          child: Text(
            '${day.dailyCaloriesPerAdult} kcal · ${formatVnd(day.dailyNetCostVnd)}',
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: AppTheme.primary,
            ),
          ),
        ),
      ],
    );
  }
}

class _EmptyDayNoticeCard extends StatelessWidget {
  const _EmptyDayNoticeCard({required this.onEditFilters});

  final VoidCallback onEditFilters;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.surfaceOf(context),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppTheme.borderColorOf(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Không có món phù hợp toàn bộ bộ lọc nghiêm ngặt trong ngày này.',
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              color: AppTheme.textPrimaryOf(context),
            ),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: onEditFilters,
            icon: const Icon(Icons.tune_rounded, size: 17),
            label: const Text('Điều chỉnh thiết bị & bộ lọc'),
          ),
        ],
      ),
    );
  }
}

class _PlannedMealCard extends StatelessWidget {
  const _PlannedMealCard({
    required this.slot,
    required this.profile,
    required this.onTap,
    required this.onSwap,
    required this.onLogToday,
  });

  final PlannedMealSlot slot;
  final MealPlannerProfile profile;
  final VoidCallback onTap;
  final VoidCallback onSwap;
  final VoidCallback onLogToday;

  @override
  Widget build(BuildContext context) {
    final recipe = slot.recipe;
    final surface = AppTheme.surfaceOf(context);
    final textPrimary = AppTheme.textPrimaryOf(context);
    final textSecondary = AppTheme.textSecondaryOf(context);
    final borderColor = AppTheme.borderColorOf(context);
    final hasSavings = slot.scaledGrossCostVnd > slot.scaledNetCostVnd;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: surface,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(18),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: borderColor),
              boxShadow: AppTheme.softShadow(opacity: 0.04, blur: 10),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: AppTheme.tintOf(
                                context,
                                AppTheme.lightGreen,
                                AppTheme.primary,
                              ),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              slot.mealSlot.label,
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800,
                                color: AppTheme.primary,
                              ),
                            ),
                          ),
                          if (slot.pantryUsedCount > 0)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: AppTheme.tintOf(
                                  context,
                                  AppTheme.lightBlue,
                                  AppTheme.blue,
                                ),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                'Tận dụng ${slot.pantryUsedCount} nguyên liệu sẵn có',
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: AppTheme.blue,
                                ),
                              ),
                            ),
                          for (final tag in slot.holisticTags)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: AppTheme.tintOf(
                                  context,
                                  AppTheme.lightGreen,
                                  AppTheme.primary,
                                ),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                tag,
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: AppTheme.primary,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          formatVnd(slot.scaledNetCostVnd),
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            color: AppTheme.primary,
                          ),
                        ),
                        if (hasSavings)
                          Text(
                            'Gốc ${formatVnd(slot.scaledGrossCostVnd)}',
                            style: TextStyle(
                              fontSize: 11,
                              decoration: TextDecoration.lineThrough,
                              color: textSecondary,
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        recipe.name,
                        style: TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w800,
                          color: textPrimary,
                        ),
                      ),
                    ),
                    Icon(
                      Icons.chevron_right_rounded,
                      size: 20,
                      color: textSecondary,
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 10,
                  runSpacing: 4,
                  children: [
                    _MetaItem(
                      icon: Icons.schedule_rounded,
                      text: '${recipe.totalMinutes} phút',
                      color: textSecondary,
                    ),
                    _MetaItem(
                      icon: Icons.local_fire_department_rounded,
                      text: '${recipe.caloriesPerServing} kcal',
                      color: AppTheme.orange,
                    ),
                    _MetaItem(
                      icon: Icons.kitchen_rounded,
                      text: recipe.requiredAppliances.isEmpty
                          ? applianceLabel('no_cook')
                          : recipe.requiredAppliances
                                .map(applianceLabel)
                                .join(', '),
                      color: textSecondary,
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final swapButton = OutlinedButton.icon(
                      onPressed: onSwap,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppTheme.primary,
                        side: BorderSide(
                          color: AppTheme.primary.withValues(alpha: 0.45),
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 9,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        textStyle: const TextStyle(
                          fontFamily: AppTheme.fontFamily,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      icon: const Icon(Icons.swap_horiz_rounded, size: 16),
                      label: const Text(
                        'Đổi món khác',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    );

                    final logButton = FilledButton.icon(
                      onPressed: onLogToday,
                      style: FilledButton.styleFrom(
                        backgroundColor: AppTheme.primary,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 9,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        textStyle: const TextStyle(
                          fontFamily: AppTheme.fontFamily,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      icon: const Icon(Icons.add_task_rounded, size: 16),
                      label: const Text(
                        'Ghi vào nhật ký hôm nay',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    );

                    if (constraints.maxWidth < 360) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          logButton,
                          const SizedBox(height: 8),
                          swapButton,
                        ],
                      );
                    }

                    return Row(
                      children: [
                        Expanded(flex: 2, child: swapButton),
                        const SizedBox(width: 8),
                        Expanded(flex: 3, child: logButton),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _GroceryCostBanner extends StatelessWidget {
  const _GroceryCostBanner({required this.plan});

  final GeneratedMealPlan plan;

  @override
  Widget build(BuildContext context) {
    final profile = plan.profile;
    final channelsText = profile.shoppingChannels.isEmpty
        ? shoppingChannelLabel('traditional_market')
        : profile.shoppingChannels.map(shoppingChannelLabel).join(', ');

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF104F35), AppTheme.primaryDark, AppTheme.primary],
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: AppTheme.primaryDark.withValues(alpha: 0.24),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.receipt_long_rounded,
                color: Colors.white,
                size: 20,
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Tổng hợp chi phí đi chợ',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '${profile.priceMultiplier.toStringAsFixed(2)}x giá',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _BannerStat(
                  label: 'Chi phí mua thêm',
                  value: formatVnd(plan.totalNetShoppingCostVnd),
                ),
              ),
              Expanded(
                child: _BannerStat(
                  label: 'Tổng nguyên liệu',
                  value: formatVnd(plan.totalGrossCostVnd),
                ),
              ),
              Expanded(
                child: _BannerStat(
                  label: 'Tiết kiệm từ bếp',
                  value: formatVnd(plan.savedByPantryVnd),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              'Kênh mua sắm: $channelsText',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: Color(0xFFECFDF5),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BannerStat extends StatelessWidget {
  const _BannerStat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 11,
            color: Colors.white.withValues(alpha: 0.85),
          ),
        ),
        const SizedBox(height: 2),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            value,
            style: const TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.w800,
              color: Colors.white,
            ),
          ),
        ),
      ],
    );
  }
}

class _ToBuyTile extends StatelessWidget {
  const _ToBuyTile({
    required this.item,
    required this.checked,
    required this.onChanged,
  });

  final GroceryListItem item;
  final bool checked;
  final ValueChanged<bool?> onChanged;

  @override
  Widget build(BuildContext context) {
    final textPrimary = AppTheme.textPrimaryOf(context);
    final textSecondary = AppTheme.textSecondaryOf(context);

    return CheckboxListTile(
      value: checked,
      onChanged: onChanged,
      activeColor: AppTheme.primary,
      controlAffinity: ListTileControlAffinity.leading,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      title: Text(
        item.name,
        style: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w700,
          decoration: checked ? TextDecoration.lineThrough : null,
          color: checked ? textSecondary : textPrimary,
        ),
      ),
      subtitle: Text(
        '${item.formattedAmount} · Dùng cho ${item.mealOccurrences} bữa',
        style: TextStyle(
          fontSize: 12,
          decoration: checked ? TextDecoration.lineThrough : null,
          color: textSecondary,
        ),
      ),
      secondary: Text(
        formatVnd(item.estimatedCostVnd),
        style: TextStyle(
          fontSize: 13.5,
          fontWeight: FontWeight.w800,
          decoration: checked ? TextDecoration.lineThrough : null,
          color: checked ? textSecondary : AppTheme.primary,
        ),
      ),
    );
  }
}

class _PantryUsedTile extends StatelessWidget {
  const _PantryUsedTile({required this.item});

  final GroceryListItem item;

  @override
  Widget build(BuildContext context) {
    final textPrimary = AppTheme.textPrimaryOf(context);
    final textSecondary = AppTheme.textSecondaryOf(context);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          const Icon(
            Icons.check_circle_rounded,
            color: AppTheme.primary,
            size: 20,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.name,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${item.formattedAmount} · Dùng cho ${item.mealOccurrences} bữa',
                  style: TextStyle(fontSize: 12, color: textSecondary),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: AppTheme.tintOf(
                    context,
                    AppTheme.lightGreen,
                    AppTheme.primary,
                  ),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Text(
                  '0đ (Có sẵn)',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.primary,
                  ),
                ),
              ),
              if (item.grossEstimatedCostVnd > 0) ...[
                const SizedBox(height: 3),
                Text(
                  'Tiết kiệm ${formatVnd(item.grossEstimatedCostVnd)}',
                  style: TextStyle(fontSize: 11, color: textSecondary),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _MiniBadge extends StatelessWidget {
  const _MiniBadge({
    required this.icon,
    required this.label,
    required this.accent,
    required this.lightTint,
  });

  final IconData icon;
  final String label;
  final Color accent;
  final Color lightTint;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: AppTheme.tintOf(context, lightTint, accent),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: accent),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: accent,
            ),
          ),
        ],
      ),
    );
  }
}

class _MetaItem extends StatelessWidget {
  const _MetaItem({
    required this.icon,
    required this.text,
    required this.color,
  });

  final IconData icon;
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: color),
        const SizedBox(width: 4),
        Flexible(
          child: Text(
            text,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ),
      ],
    );
  }
}

class _MiniTag extends StatelessWidget {
  const _MiniTag({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Text(
      label,
      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: color),
    );
  }
}

class _SavingsCard extends StatelessWidget {
  const _SavingsCard({required this.plan});
  final GeneratedMealPlan plan;

  @override
  Widget build(BuildContext context) {
    final ratio = plan.totalGrossCostVnd == 0
        ? 0.0
        : plan.savedByPantryVnd / plan.totalGrossCostVnd;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.savings_outlined, color: AppTheme.primary),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Hiệu quả tiết kiệm chi phí',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              '${formatVnd(plan.savedByPantryVnd)} · ${(ratio * 100).toStringAsFixed(1)}%',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            LinearProgressIndicator(
              value: ratio,
              minHeight: 7,
              borderRadius: BorderRadius.circular(8),
            ),
            const SizedBox(height: 8),
            Text(
              plan.savedByPantryVnd == 0
                  ? 'Chưa tận dụng nguyên liệu trong tủ lạnh.'
                  : 'Ước tính khi dùng đủ ${plan.distinctPantryIngredientsUsed} nguyên liệu có sẵn trong tủ lạnh.',
            ),
          ],
        ),
      ),
    );
  }
}
