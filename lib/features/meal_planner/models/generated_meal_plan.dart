import '../../../models/nutrition.dart';
import 'meal_planner_constants.dart';
import 'meal_planner_profile.dart';
import 'smart_recipe.dart';

/// Một bữa ăn đã được xếp lịch trong thực đơn tuần.
class PlannedMealSlot {
  final int dayOfWeek;
  final String mealType;
  final SmartRecipe recipe;
  final int scaledGrossCostVnd;
  final int scaledNetCostVnd;
  final List<String> matchedPantryTags;
  final List<String> holisticTags;
  final double score;

  const PlannedMealSlot({
    required this.dayOfWeek,
    required this.mealType,
    required this.recipe,
    required this.scaledGrossCostVnd,
    required this.scaledNetCostVnd,
    required this.matchedPantryTags,
    this.holisticTags = const [],
    this.score = 0,
  });

  MealSlot get mealSlot => MealSlot.fromStoreName(mealType);

  int get pantryUsedCount => matchedPantryTags.length;
}

/// Toàn bộ các bữa ăn được xếp cho một ngày trong tuần.
class PlannedDayMeals {
  final int dayOfWeek;
  final List<PlannedMealSlot> meals;

  const PlannedDayMeals({
    required this.dayOfWeek,
    required this.meals,
  });

  String get shortDayLabel => kDayLabels[dayOfWeek] ?? 'T2';

  String get fullDayLabel => kFullDayLabels[dayOfWeek] ?? 'Thứ Hai';

  int get dailyCaloriesPerAdult =>
      meals.fold(0, (s, m) => s + m.recipe.caloriesPerServing);

  double get dailyProteinPerAdult =>
      meals.fold(0.0, (s, m) => s + m.recipe.protein);

  int get dailyNetCostVnd => meals.fold(0, (s, m) => s + m.scaledNetCostVnd);

  int get dailyGrossCostVnd =>
      meals.fold(0, (s, m) => s + m.scaledGrossCostVnd);
}

/// Một dòng nguyên liệu đã cộng gộp cho danh sách đi chợ hoặc tủ lạnh.
class GroceryListItem {
  final String key;
  final String name;
  final String tag;
  final double totalAmount;
  final String unit;
  final int estimatedCostVnd;
  final int grossEstimatedCostVnd;
  final bool inPantry;
  final int mealOccurrences;

  const GroceryListItem({
    required this.key,
    required this.name,
    required this.tag,
    required this.totalAmount,
    required this.unit,
    required this.estimatedCostVnd,
    required this.grossEstimatedCostVnd,
    required this.inPantry,
    required this.mealOccurrences,
  });

  String get formattedAmount {
    final amountText = (totalAmount - totalAmount.roundToDouble()).abs() < 0.05
        ? totalAmount.round().toString()
        : totalAmount.toStringAsFixed(1);
    return unit.isEmpty ? amountText : '$amountText $unit';
  }
}

/// Kết quả thực đơn và bảng đi chợ được sinh ra từ [SmartMealPlannerEngine].
class GeneratedMealPlan {
  final MealPlannerProfile profile;
  final List<PlannedDayMeals> days;
  final List<GroceryListItem> toBuyItems;
  final List<GroceryListItem> pantryUsedItems;
  final int totalNetShoppingCostVnd;
  final int totalGrossCostVnd;
  final int savedByPantryVnd;
  final int averageDailyCaloriesPerAdult;
  final int distinctPantryIngredientsUsed;
  final List<String> relaxationNotices;
  final List<String> holisticHighlights;

  const GeneratedMealPlan({
    required this.profile,
    required this.days,
    required this.toBuyItems,
    required this.pantryUsedItems,
    required this.totalNetShoppingCostVnd,
    required this.totalGrossCostVnd,
    required this.savedByPantryVnd,
    required this.averageDailyCaloriesPerAdult,
    required this.distinctPantryIngredientsUsed,
    this.relaxationNotices = const [],
    this.holisticHighlights = const [],
  });

  int get totalPlannedSlots => days.fold(0, (s, d) => s + d.meals.length);
}
