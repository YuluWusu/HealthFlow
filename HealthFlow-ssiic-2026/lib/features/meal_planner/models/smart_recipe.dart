import '../../../models/nutrition.dart';
import 'meal_planner_profile.dart';

/// Nguyên liệu trong công thức món ăn, định lượng theo 1 người lớn.
class RecipeIngredient {
  final String name;
  final double amountPerAdult;
  final String unit;
  final String tag;
  final int estimatedVnd;

  const RecipeIngredient({
    required this.name,
    required this.amountPerAdult,
    required this.unit,
    required this.tag,
    required this.estimatedVnd,
  });

  double scaledAmount(double servingMultiplier) =>
      amountPerAdult * servingMultiplier;

  int scaledCostVnd({
    required double servingMultiplier,
    double priceMultiplier = 1.0,
  }) =>
      (estimatedVnd * servingMultiplier * priceMultiplier).round();

  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'amountPerAdult': amountPerAdult,
      'unit': unit,
      'tag': tag,
      'estimatedVnd': estimatedVnd,
    };
  }

  factory RecipeIngredient.fromJson(Map<String, dynamic> json) {
    return RecipeIngredient(
      name: json['name'] as String? ?? '',
      amountPerAdult: (json['amountPerAdult'] as num?)?.toDouble() ?? 0.0,
      unit: json['unit'] as String? ?? 'g',
      tag: json['tag'] as String? ?? '',
      estimatedVnd: (json['estimatedVnd'] as num?)?.toInt() ?? 0,
    );
  }
}

/// Công thức món ăn dùng cho Smart Meal Planner.
class SmartRecipe {
  final String id;
  final String name;
  final String description;
  final List<String> meals;
  final int prepMinutes;
  final int cookMinutes;
  final String difficulty;
  final int caloriesPerServing;
  final double protein;
  final double carbs;
  final double fat;
  final double fiber;
  final int baseCostVnd;
  final List<String> requiredAppliances;
  final List<String> diets;
  final List<String> vibes;
  final List<String> allergens;
  final List<String> ingredientTags;
  final List<RecipeIngredient> ingredients;
  final List<String> steps;

  const SmartRecipe({
    required this.id,
    required this.name,
    this.description = '',
    required this.meals,
    this.prepMinutes = 10,
    this.cookMinutes = 15,
    this.difficulty = 'easy',
    required this.caloriesPerServing,
    this.protein = 0,
    this.carbs = 0,
    this.fat = 0,
    this.fiber = 0,
    this.baseCostVnd = 30000,
    this.requiredAppliances = const ['stove'],
    this.diets = const ['none'],
    this.vibes = const [],
    this.allergens = const [],
    this.ingredientTags = const [],
    this.ingredients = const [],
    this.steps = const [],
  });

  int get totalMinutes => prepMinutes + cookMinutes;

  Set<String> get allIngredientTags => {
        ...ingredientTags,
        for (final i in ingredients)
          if (i.tag.isNotEmpty) i.tag,
      };

  List<String> matchedPantryTags(Iterable<String> pantry) {
    final pantrySet = pantry.toSet();
    if (pantrySet.isEmpty) return const [];
    return allIngredientTags.where(pantrySet.contains).toList();
  }

  int grossCostForProfile(MealPlannerProfile profile) {
    final ingredientSum = ingredients.fold<int>(
      0,
      (sum, item) =>
          sum +
          item.scaledCostVnd(
            servingMultiplier: profile.servingMultiplier,
            priceMultiplier: profile.priceMultiplier,
          ),
    );
    if (ingredients.isNotEmpty && ingredientSum > 0) {
      return ingredientSum;
    }
    return (baseCostVnd * profile.servingMultiplier * profile.priceMultiplier)
        .round();
  }

  int netShoppingCostForProfile(MealPlannerProfile profile) {
    final pantrySet = profile.pantryIngredients.toSet();
    if (ingredients.isNotEmpty &&
        ingredients.any((item) => item.estimatedVnd > 0)) {
      return ingredients
          .where((item) => !pantrySet.contains(item.tag))
          .fold<int>(
            0,
            (sum, item) =>
                sum +
                item.scaledCostVnd(
                  servingMultiplier: profile.servingMultiplier,
                  priceMultiplier: profile.priceMultiplier,
                ),
          );
    }
    final gross = grossCostForProfile(profile);
    final tags = allIngredientTags;
    if (tags.isEmpty || pantrySet.isEmpty) return gross;
    final matched = tags.where(pantrySet.contains).length;
    final missingRatio = ((tags.length - matched) / tags.length).clamp(0.0, 1.0);
    return (gross * missingRatio).round();
  }

  FoodItem toFoodItem() {
    return FoodItem(
      id: 'smart-$id',
      name: name,
      category: FoodCategory.vietnamese,
      calories: caloriesPerServing,
      protein: protein,
      carbs: carbs,
      fat: fat,
      fiber: fiber,
      servingLabel: '1 phần ($totalMinutes phút)',
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'description': description,
      'meals': List<String>.from(meals),
      'prepMinutes': prepMinutes,
      'cookMinutes': cookMinutes,
      'difficulty': difficulty,
      'caloriesPerServing': caloriesPerServing,
      'protein': protein,
      'carbs': carbs,
      'fat': fat,
      'fiber': fiber,
      'baseCostVnd': baseCostVnd,
      'requiredAppliances': List<String>.from(requiredAppliances),
      'diets': List<String>.from(diets),
      'vibes': List<String>.from(vibes),
      'allergens': List<String>.from(allergens),
      'ingredientTags': List<String>.from(ingredientTags),
      'ingredients': ingredients.map((i) => i.toMap()).toList(),
      'steps': List<String>.from(steps),
    };
  }

  factory SmartRecipe.fromJson(Map<String, dynamic> json) {
    List<String> readStrings(String key) {
      final raw = json[key];
      if (raw is! List) return const [];
      return raw.map((e) => e.toString()).toList();
    }

    final rawIngredients = json['ingredients'];
    final parsedIngredients = rawIngredients is List
        ? rawIngredients
            .whereType<Map<String, dynamic>>()
            .map(RecipeIngredient.fromJson)
            .toList()
        : const <RecipeIngredient>[];

    return SmartRecipe(
      id: json['id'] as String,
      name: json['name'] as String,
      description: json['description'] as String? ?? '',
      meals: readStrings('meals'),
      prepMinutes: (json['prepMinutes'] as num?)?.toInt() ?? 10,
      cookMinutes: (json['cookMinutes'] as num?)?.toInt() ?? 15,
      difficulty: json['difficulty'] as String? ?? 'easy',
      caloriesPerServing: (json['caloriesPerServing'] as num).toInt(),
      protein: (json['protein'] as num?)?.toDouble() ?? 0.0,
      carbs: (json['carbs'] as num?)?.toDouble() ?? 0.0,
      fat: (json['fat'] as num?)?.toDouble() ?? 0.0,
      fiber: (json['fiber'] as num?)?.toDouble() ?? 0.0,
      baseCostVnd: (json['baseCostVnd'] as num?)?.toInt() ?? 0,
      requiredAppliances: readStrings('requiredAppliances'),
      diets: readStrings('diets'),
      vibes: readStrings('vibes'),
      allergens: readStrings('allergens'),
      ingredientTags: readStrings('ingredientTags'),
      ingredients: parsedIngredients,
      steps: readStrings('steps'),
    );
  }
}
