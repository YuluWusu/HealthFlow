import 'dart:convert';

import 'meal_planner_constants.dart';

/// Hồ sơ sở thích, ngân sách và điều kiện bếp cho Smart Meal Planner.
class MealPlannerProfile {
  static const String storageKey = 'hf_meal_planner_profile_v1';

  static String storageKeyForUser([String? userId]) =>
      (userId == null || userId.isEmpty) ? storageKey : '${storageKey}_$userId';

  final List<String> shoppingChannels;
  final int adults;
  final int children;
  final List<String> selectedMeals;
  final List<int> selectedDays;
  final List<String> appliances;
  final String diet;
  final List<String> vibes;
  final bool hasCalorieGoal;
  final int dailyCalorieTarget;
  final List<String> allergens;
  final List<String> dislikedIngredients;
  final List<String> pantryIngredients;
  final int budgetVnd;
  final String? userId;
  final DateTime? updatedAt;

  const MealPlannerProfile({
    this.shoppingChannels = const ['traditional_market'],
    this.adults = 1,
    this.children = 0,
    this.selectedMeals = const ['breakfast', 'lunch', 'dinner'],
    this.selectedDays = const [1, 2, 3, 4, 5, 6, 7],
    this.appliances = const ['stove', 'rice_cooker'],
    this.diet = 'none',
    this.vibes = const ['family', 'quick_easy'],
    this.hasCalorieGoal = false,
    this.dailyCalorieTarget = 2000,
    this.allergens = const [],
    this.dislikedIngredients = const [],
    this.pantryIngredients = const [],
    this.budgetVnd = 350000,
    this.userId,
    this.updatedAt,
  });

  double get servingMultiplier =>
      (adults < 1 ? 1 : adults) + 0.6 * (children < 0 ? 0 : children);

  double get priceMultiplier {
    if (shoppingChannels.isEmpty) return 1.0;
    var sum = 0.0;
    for (final channel in shoppingChannels) {
      sum += shoppingChannelMultiplier(channel);
    }
    return sum / shoppingChannels.length;
  }

  int get totalPlannedMeals =>
      (selectedDays.isEmpty ? 1 : selectedDays.length) *
      (selectedMeals.isEmpty ? 1 : selectedMeals.length);

  int get averageBudgetPerMealVnd => (budgetVnd / totalPlannedMeals).round();

  int get averageBudgetPerPersonMealVnd =>
      (budgetVnd / (totalPlannedMeals * servingMultiplier)).round();

  MealPlannerProfile copyWith({
    List<String>? shoppingChannels,
    int? adults,
    int? children,
    List<String>? selectedMeals,
    List<int>? selectedDays,
    List<String>? appliances,
    String? diet,
    List<String>? vibes,
    bool? hasCalorieGoal,
    int? dailyCalorieTarget,
    List<String>? allergens,
    List<String>? dislikedIngredients,
    List<String>? pantryIngredients,
    int? budgetVnd,
    String? userId,
    bool clearUserId = false,
    DateTime? updatedAt,
    bool clearUpdatedAt = false,
  }) {
    return MealPlannerProfile(
      shoppingChannels: shoppingChannels ?? this.shoppingChannels,
      adults: adults ?? this.adults,
      children: children ?? this.children,
      selectedMeals: selectedMeals ?? this.selectedMeals,
      selectedDays: selectedDays ?? this.selectedDays,
      appliances: appliances ?? this.appliances,
      diet: diet ?? this.diet,
      vibes: vibes ?? this.vibes,
      hasCalorieGoal: hasCalorieGoal ?? this.hasCalorieGoal,
      dailyCalorieTarget: dailyCalorieTarget ?? this.dailyCalorieTarget,
      allergens: allergens ?? this.allergens,
      dislikedIngredients: dislikedIngredients ?? this.dislikedIngredients,
      pantryIngredients: pantryIngredients ?? this.pantryIngredients,
      budgetVnd: budgetVnd ?? this.budgetVnd,
      userId: clearUserId ? null : (userId ?? this.userId),
      updatedAt: clearUpdatedAt ? null : (updatedAt ?? this.updatedAt),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'shoppingChannels': List<String>.from(shoppingChannels),
      'adults': adults,
      'children': children,
      'selectedMeals': List<String>.from(selectedMeals),
      'selectedDays': List<int>.from(selectedDays),
      'appliances': List<String>.from(appliances),
      'diet': diet,
      'vibes': List<String>.from(vibes),
      'hasCalorieGoal': hasCalorieGoal,
      'dailyCalorieTarget': dailyCalorieTarget,
      'allergens': List<String>.from(allergens),
      'dislikedIngredients': List<String>.from(dislikedIngredients),
      'pantryIngredients': List<String>.from(pantryIngredients),
      'budgetVnd': budgetVnd,
      'userId': userId,
      'updatedAt': updatedAt?.toIso8601String(),
    };
  }

  factory MealPlannerProfile.fromMap(Map<String, dynamic> map) {
    List<String> readStringList(String key, List<String> fallback) {
      final raw = map[key];
      if (raw is! List) return fallback;
      return raw.map((e) => e.toString()).toList();
    }

    List<int> readIntList(String key, List<int> fallback) {
      final raw = map[key];
      if (raw is! List) return fallback;
      return raw
          .map((e) => e is num ? e.toInt() : int.tryParse(e.toString()))
          .whereType<int>()
          .toList();
    }

    DateTime? parseUpdatedAt(dynamic raw) {
      if (raw == null) return null;
      if (raw is String && raw.isNotEmpty) return DateTime.tryParse(raw);
      if (raw is num) {
        return DateTime.fromMillisecondsSinceEpoch(raw.toInt());
      }
      return null;
    }

    return MealPlannerProfile(
      shoppingChannels:
          readStringList('shoppingChannels', const ['traditional_market']),
      adults: (map['adults'] as num?)?.toInt() ?? 1,
      children: (map['children'] as num?)?.toInt() ?? 0,
      selectedMeals: readStringList(
        'selectedMeals',
        const ['breakfast', 'lunch', 'dinner'],
      ),
      selectedDays: readIntList('selectedDays', const [1, 2, 3, 4, 5, 6, 7]),
      appliances: readStringList('appliances', const ['stove', 'rice_cooker']),
      diet: map['diet'] as String? ?? 'none',
      vibes: readStringList('vibes', const ['family', 'quick_easy']),
      hasCalorieGoal: map['hasCalorieGoal'] as bool? ?? false,
      dailyCalorieTarget: (map['dailyCalorieTarget'] as num?)?.toInt() ?? 2000,
      allergens: readStringList('allergens', const []),
      dislikedIngredients: readStringList('dislikedIngredients', const []),
      pantryIngredients: readStringList('pantryIngredients', const []),
      budgetVnd: (map['budgetVnd'] as num?)?.toInt() ?? 350000,
      userId: map['userId'] as String?,
      updatedAt: parseUpdatedAt(map['updatedAt']),
    );
  }

  String toJson() => jsonEncode(toMap());

  factory MealPlannerProfile.fromJson(String jsonStr) =>
      MealPlannerProfile.fromMap(jsonDecode(jsonStr) as Map<String, dynamic>);
}
