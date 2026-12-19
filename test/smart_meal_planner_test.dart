import 'package:healthcare/features/meal_planner/widgets/recipe_thumbnail.dart';
import 'package:healthcare/features/meal_planner/services/grocery_export.dart';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:healthcare/data/account_store.dart';
import 'package:healthcare/data/app_scope.dart';
import 'package:healthcare/data/auth_repository.dart';
import 'package:healthcare/data/auth_scope.dart';
import 'package:healthcare/data/db/app_database.dart';
import 'package:healthcare/data/db/tables/nutrition_tables.dart';
import 'package:healthcare/data/nutrition_cloud.dart';
import 'package:healthcare/data/nutrition_repository.dart';
import 'package:healthcare/data/sqflite_nutrition_store.dart';
import 'package:healthcare/features/meal_planner/models/generated_meal_plan.dart';
import 'package:healthcare/features/meal_planner/models/meal_planner_constants.dart';
import 'package:healthcare/features/meal_planner/models/meal_planner_profile.dart';
import 'package:healthcare/features/meal_planner/models/smart_recipe.dart';
import 'package:healthcare/features/meal_planner/screens/meal_plan_result_screen.dart';
import 'package:healthcare/features/meal_planner/screens/meal_planner_wizard_screen.dart';
import 'package:healthcare/features/meal_planner/services/smart_meal_planner_engine.dart';
import 'package:healthcare/features/meal_planner/services/smart_recipe_source.dart';
import 'package:healthcare/features/meal_planner/widgets/appliance_grid_card.dart';
import 'package:healthcare/theme/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

const Map<String, Set<String>> _kAllergenBlockedTags = {
  'seafood': {'fish', 'shrimp', 'shrimp_paste'},
  'shellfish': {'shrimp', 'shrimp_paste'},
  'peanut': {'peanut'},
  'dairy': {'milk', 'yogurt', 'cheese'},
  'egg': {'egg'},
  'soy': {'tofu', 'edamame'},
  'sesame': {'sesame'},
  'gluten': {'bread'},
};

const Set<String> _kVeganForbiddenTags = {
  'chicken',
  'pork',
  'beef',
  'fish',
  'shrimp',
  'offal',
  'egg',
  'milk',
  'yogurt',
  'cheese',
  'honey',
  'shrimp_paste',
};

const Set<String> _kVeganForbiddenAllergens = {
  'egg',
  'dairy',
  'seafood',
  'shellfish',
};

const Set<String> _kVegetarianForbiddenTags = {
  'chicken',
  'pork',
  'beef',
  'fish',
  'shrimp',
  'offal',
  'shrimp_paste',
};

const Set<String> _kVegetarianForbiddenAllergens = {
  'seafood',
  'shellfish',
};

class _FakeNutritionCloud implements NutritionCloud {
  bool offline = false;
  final Map<String, Map<String, Map<String, Object?>>> docs = {};

  @override
  Future<void> put(
    String userId,
    String col,
    String id,
    Map<String, Object?> data,
  ) async {
    if (offline) throw Exception('offline');
    (docs['$userId/$col'] ??= {})[id] = {'id': id, ...data};
  }

  @override
  Future<void> remove(String userId, String col, String id) async {
    if (offline) throw Exception('offline');
    docs['$userId/$col']?.remove(id);
  }

  @override
  Future<Map<String, Map<String, Map<String, Object?>>>> pull(
    String userId,
  ) async =>
      {
        for (final col in NutritionCloud.cols) col: docs['$userId/$col'] ?? {},
      };
}

List<SmartRecipe> _loadCatalogFromDisk() {
  final raw = File('assets/data/smart_recipes.json').readAsStringSync();
  return SmartRecipeSource.parseJsonString(raw);
}

List<PlannedMealSlot> _allSlots(GeneratedMealPlan plan) => [
      for (final day in plan.days) ...day.meals,
    ];

void main() {
  late List<SmartRecipe> catalog;

  setUpAll(() {
    catalog = _loadCatalogFromDisk();
  });

  group('1. Catalog Integrity (assets/data/smart_recipes.json)', () {
    test(
      'loads >= 48 valid recipes with unique IDs, steps, tags, diets and appliances',
      () {
        expect(catalog.length, greaterThanOrEqualTo(48));

        final validMeals = kMealTypeOptions.map((o) => o.id).toSet();
        final validAppliances = kApplianceOptions.map((o) => o.id).toSet();
        final validDiets = kDietOptions.map((o) => o.id).toSet();
        final validVibes = kVibeOptions.map((o) => o.id).toSet();
        final validAllergens = kAllergenOptions.map((o) => o.id).toSet();

        final ids = <String>{};
        final dietCounts = <String, int>{};
        final applianceCounts = <String, int>{};
        final singleApplianceCounts = <String, int>{};
        final mealCounts = <String, int>{};
        final vibeCounts = <String, int>{};

        for (final recipe in catalog) {
          expect(
            ids.add(recipe.id),
            isTrue,
            reason: 'Duplicate recipe id: ${recipe.id}',
          );
          expect(recipe.id.trim(), isNotEmpty);
          expect(recipe.name.trim(), isNotEmpty);
          expect(recipe.description.trim(), isNotEmpty);
          expect(
            recipe.difficulty,
            anyOf('easy', 'medium', 'hard'),
            reason: 'Invalid difficulty on ${recipe.id}',
          );
          expect(
            recipe.steps.length,
            inInclusiveRange(3, 6),
            reason: '${recipe.id} must have 3..6 steps',
          );
          for (final step in recipe.steps) {
            expect(step.trim(), isNotEmpty);
          }

          expect(recipe.caloriesPerServing, greaterThan(0), reason: recipe.id);
          expect(recipe.baseCostVnd, greaterThan(0), reason: recipe.id);
          expect(recipe.meals, isNotEmpty, reason: recipe.id);
          expect(recipe.requiredAppliances, isNotEmpty, reason: recipe.id);
          expect(recipe.diets, isNotEmpty, reason: recipe.id);
          expect(recipe.ingredients, isNotEmpty, reason: recipe.id);

          for (final meal in recipe.meals) {
            expect(
              validMeals.contains(meal),
              isTrue,
              reason: '${recipe.id}: $meal',
            );
            mealCounts[meal] = (mealCounts[meal] ?? 0) + 1;
          }
          for (final app in recipe.requiredAppliances) {
            expect(
              validAppliances.contains(app),
              isTrue,
              reason: '${recipe.id}: $app',
            );
            applianceCounts[app] = (applianceCounts[app] ?? 0) + 1;
          }
          if (recipe.requiredAppliances.length == 1) {
            final app = recipe.requiredAppliances.single;
            singleApplianceCounts[app] = (singleApplianceCounts[app] ?? 0) + 1;
          }
          for (final diet in recipe.diets) {
            expect(
              validDiets.contains(diet),
              isTrue,
              reason: '${recipe.id}: $diet',
            );
            dietCounts[diet] = (dietCounts[diet] ?? 0) + 1;
          }
          for (final vibe in recipe.vibes) {
            expect(
              validVibes.contains(vibe),
              isTrue,
              reason: '${recipe.id}: $vibe',
            );
            vibeCounts[vibe] = (vibeCounts[vibe] ?? 0) + 1;
          }
          for (final allergen in recipe.allergens) {
            expect(
              validAllergens.contains(allergen),
              isTrue,
              reason: '${recipe.id}: $allergen',
            );
          }

          for (final ing in recipe.ingredients) {
            expect(ing.name.trim(), isNotEmpty, reason: recipe.id);
            expect(
              ing.amountPerAdult,
              greaterThan(0),
              reason: '${recipe.id}: ${ing.name}',
            );
            expect(
              ing.unit.trim(),
              isNotEmpty,
              reason: '${recipe.id}: ${ing.name}',
            );
            expect(
              ing.tag.trim(),
              isNotEmpty,
              reason: '${recipe.id}: ${ing.name}',
            );
            expect(
              ing.estimatedVnd,
              greaterThan(0),
              reason: '${recipe.id}: ${ing.name}',
            );
            expect(
              recipe.ingredientTags.contains(ing.tag),
              isTrue,
              reason:
                  '${recipe.id} missing ingredient tag "${ing.tag}" in ingredientTags',
            );
          }

          if (recipe.diets.contains('vegan')) {
            expect(
              recipe.allIngredientTags.any(_kVeganForbiddenTags.contains),
              isFalse,
              reason: 'Vegan recipe ${recipe.id} has non-vegan ingredient tag',
            );
            expect(
              recipe.allergens.any(_kVeganForbiddenAllergens.contains),
              isFalse,
              reason: 'Vegan recipe ${recipe.id} has non-vegan allergen',
            );
          }
          if (recipe.diets.contains('vegetarian')) {
            expect(
              recipe.allIngredientTags.any(_kVegetarianForbiddenTags.contains),
              isFalse,
              reason: 'Vegetarian recipe ${recipe.id} has meat/seafood tag',
            );
            expect(
              recipe.allergens.any(_kVegetarianForbiddenAllergens.contains),
              isFalse,
              reason: 'Vegetarian recipe ${recipe.id} has seafood allergen',
            );
          }
        }

        for (final diet in [
          'vegetarian',
          'vegan',
          'keto',
          'mediterranean',
          'glp1',
          'low_carb',
          'eat_clean',
        ]) {
          expect(
            dietCounts[diet] ?? 0,
            greaterThan(0),
            reason: 'Catalog must cover diet "$diet"',
          );
        }

        for (final app in [
          'stove',
          'rice_cooker',
          'air_fryer',
          'microwave',
          'oven',
          'blender',
          'no_cook',
        ]) {
          expect(
            applianceCounts[app] ?? 0,
            greaterThan(0),
            reason: 'Catalog must cover appliance "$app"',
          );
          expect(
            singleApplianceCounts[app] ?? 0,
            greaterThan(0),
            reason: 'Catalog must have single-appliance options for "$app"',
          );
        }

        for (final meal in validMeals) {
          expect(
            mealCounts[meal] ?? 0,
            greaterThan(0),
            reason: 'Missing meal $meal',
          );
        }
        for (final vibe in validVibes) {
          expect(
            vibeCounts[vibe] ?? 0,
            greaterThan(0),
            reason: 'Missing vibe $vibe',
          );
        }
      },
    );
  });

  group('2. Hard Filter 100% Guarantee', () {
    final allAppliances = kApplianceOptions.map((o) => o.id).toList();

    test('allergens never leak into generated plans', () {
      const allergens = [
        'seafood',
        'shellfish',
        'peanut',
        'dairy',
        'egg',
        'soy',
        'sesame',
        'gluten',
      ];

      for (final allergen in allergens) {
        final profile = MealPlannerProfile(
          appliances: allAppliances,
          allergens: [allergen],
          budgetVnd: 1500000,
        );
        final plan = SmartMealPlannerEngine.generate(
          catalog: catalog,
          profile: profile,
        );
        final slots = _allSlots(plan);
        expect(
          slots,
          isNotEmpty,
          reason: 'Expected slots for allergen=$allergen',
        );

        for (final slot in slots) {
          expect(
            SmartMealPlannerEngine.passesHardFilter(slot.recipe, profile),
            isTrue,
          );
          expect(slot.recipe.allergens, isNot(contains(allergen)));
          if (allergen == 'seafood') {
            expect(slot.recipe.allergens, isNot(contains('shellfish')));
          }
          final blockedTags = _kAllergenBlockedTags[allergen] ?? const {};
          expect(
            slot.recipe.allIngredientTags.any(blockedTags.contains),
            isFalse,
            reason: '${slot.recipe.id} leaked tag for allergen $allergen',
          );
        }
      }

      final combinedProfile = MealPlannerProfile(
        appliances: allAppliances,
        allergens: const ['seafood', 'shellfish', 'peanut', 'dairy', 'egg'],
        budgetVnd: 1500000,
      );
      final combinedPlan = SmartMealPlannerEngine.generate(
        catalog: catalog,
        profile: combinedProfile,
      );
      final combinedSlots = _allSlots(combinedPlan);
      expect(combinedSlots, isNotEmpty);
      for (final slot in combinedSlots) {
        expect(
          SmartMealPlannerEngine.passesHardFilter(slot.recipe, combinedProfile),
          isTrue,
        );
      }
    });

    test('disliked ingredients never leak into generated plans', () {
      const dislikes = [
        'onion',
        'coriander',
        'bitter_melon',
        'offal',
        'shrimp_paste',
      ];

      for (final dislike in dislikes) {
        final profile = MealPlannerProfile(
          appliances: allAppliances,
          dislikedIngredients: [dislike],
          budgetVnd: 1500000,
        );
        final plan = SmartMealPlannerEngine.generate(
          catalog: catalog,
          profile: profile,
        );
        final slots = _allSlots(plan);
        expect(slots, isNotEmpty);
        for (final slot in slots) {
          expect(
            slot.recipe.allIngredientTags.contains(dislike),
            isFalse,
            reason: '${slot.recipe.id} contains disliked $dislike',
          );
        }
      }

      final allDislikedProfile = MealPlannerProfile(
        appliances: allAppliances,
        dislikedIngredients: dislikes,
        budgetVnd: 1500000,
      );
      final plan = SmartMealPlannerEngine.generate(
        catalog: catalog,
        profile: allDislikedProfile,
      );
      expect(_allSlots(plan), isNotEmpty);
      for (final slot in _allSlots(plan)) {
        expect(
          slot.recipe.allIngredientTags.any(dislikes.contains),
          isFalse,
        );
      }
    });

    test('diets strictly exclude incompatible dishes', () {
      const diets = [
        'vegan',
        'vegetarian',
        'keto',
        'glp1',
        'eat_clean',
        'mediterranean',
        'low_carb',
      ];

      for (final diet in diets) {
        final profile = MealPlannerProfile(
          appliances: allAppliances,
          diet: diet,
          budgetVnd: 1500000,
        );
        final plan = SmartMealPlannerEngine.generate(
          catalog: catalog,
          profile: profile,
        );
        final slots = _allSlots(plan);
        expect(slots, isNotEmpty, reason: 'Expected slots for diet=$diet');

        for (final slot in slots) {
          expect(slot.recipe.diets, contains(diet));
          if (diet == 'vegan') {
            expect(
              slot.recipe.allIngredientTags.any(_kVeganForbiddenTags.contains),
              isFalse,
            );
            expect(
              slot.recipe.allergens.any(_kVeganForbiddenAllergens.contains),
              isFalse,
            );
          } else if (diet == 'vegetarian') {
            expect(
              slot.recipe.allIngredientTags
                  .any(_kVegetarianForbiddenTags.contains),
              isFalse,
            );
            expect(
              slot.recipe.allergens
                  .any(_kVegetarianForbiddenAllergens.contains),
              isFalse,
            );
          }
        }
      }
    });

    test(
      'missing appliances never leak even when soft filters trigger relaxation',
      () {
        for (final singleAppliance in ['no_cook', 'microwave', 'air_fryer']) {
          final profile = MealPlannerProfile(
            appliances: [singleAppliance],
            vibes: const ['comfort', 'high_protein'],
            budgetVnd: 50000,
            selectedDays: const [1, 2, 3, 4, 5, 6, 7],
            selectedMeals: const ['breakfast', 'lunch', 'dinner'],
          );
          final plan = SmartMealPlannerEngine.generate(
            catalog: catalog,
            profile: profile,
          );
          final slots = _allSlots(plan);
          expect(slots.length, 21);
          expect(plan.relaxationNotices, isNotEmpty);

          for (final slot in slots) {
            expect(
              SmartMealPlannerEngine.passesHardFilter(slot.recipe, profile),
              isTrue,
            );
            for (final req in slot.recipe.requiredAppliances) {
              expect(
                req == 'no_cook' || req == singleAppliance,
                isTrue,
                reason:
                    '${slot.recipe.id} requires $req which is missing from [$singleAppliance]',
              );
            }
          }
        }

        const emptyApplianceProfile = MealPlannerProfile(
          appliances: [],
          budgetVnd: 1000000,
        );
        final noCookPlan = SmartMealPlannerEngine.generate(
          catalog: catalog,
          profile: emptyApplianceProfile,
        );
        expect(_allSlots(noCookPlan), isNotEmpty);
        for (final slot in _allSlots(noCookPlan)) {
          expect(slot.recipe.requiredAppliances, everyElement('no_cook'));
        }
      },
    );

    test(
      'empty hardPool never crashes and returns clear relaxationNotices with 0 leaks',
      () {
        final impossibleCatalogProfile = MealPlannerProfile(
          diet: 'vegan',
          appliances: const ['oven'],
          allergens: const ['soy', 'gluten', 'sesame', 'peanut'],
          dislikedIngredients:
              kDislikeIngredientOptions.map((o) => o.id).toList(),
        );
        expect(
          catalog.where(
            (r) => SmartMealPlannerEngine.passesHardFilter(
              r,
              impossibleCatalogProfile,
            ),
          ),
          isEmpty,
        );

        final plan = SmartMealPlannerEngine.generate(
          catalog: catalog,
          profile: impossibleCatalogProfile,
        );
        expect(plan.days.length, 7);
        expect(plan.totalPlannedSlots, 0);
        expect(plan.toBuyItems, isEmpty);
        expect(plan.pantryUsedItems, isEmpty);
        expect(plan.totalNetShoppingCostVnd, 0);
        expect(plan.totalGrossCostVnd, 0);
        expect(plan.relaxationNotices, isNotEmpty);
        expect(plan.relaxationNotices.first, contains('Không tìm thấy món'));

        const syntheticOnlyPork = [
          SmartRecipe(
            id: 'syn-pork',
            name: 'Thịt kho',
            meals: ['lunch'],
            caloriesPerServing: 500,
            requiredAppliances: ['stove'],
            diets: ['none'],
            ingredientTags: ['pork'],
            ingredients: [
              RecipeIngredient(
                name: 'Thịt heo',
                amountPerAdult: 150,
                unit: 'g',
                tag: 'pork',
                estimatedVnd: 30000,
              ),
            ],
            steps: ['Bước 1', 'Bước 2', 'Bước 3'],
          ),
        ];
        final veganPlan = SmartMealPlannerEngine.generate(
          catalog: syntheticOnlyPork,
          profile: const MealPlannerProfile(diet: 'vegan'),
        );
        expect(veganPlan.totalPlannedSlots, 0);
        expect(veganPlan.relaxationNotices, isNotEmpty);
      },
    );
  });

  group('3. Pantry Prioritization & Subtraction', () {
    test(
      'scoreRecipe ranks pantry-matching dishes higher than non-pantry dishes',
      () {
        const pantryMatchRecipe = SmartRecipe(
          id: 'pantry-match',
          name: 'Cơm gà xào cà chua',
          meals: ['lunch'],
          caloriesPerServing: 480,
          baseCostVnd: 40000,
          requiredAppliances: ['stove'],
          diets: ['none'],
          vibes: ['family'],
          ingredientTags: ['chicken', 'tomato', 'rice'],
          ingredients: [
            RecipeIngredient(
              name: 'Ức gà',
              amountPerAdult: 150,
              unit: 'g',
              tag: 'chicken',
              estimatedVnd: 20000,
            ),
            RecipeIngredient(
              name: 'Cà chua',
              amountPerAdult: 100,
              unit: 'g',
              tag: 'tomato',
              estimatedVnd: 10000,
            ),
            RecipeIngredient(
              name: 'Gạo trắng',
              amountPerAdult: 100,
              unit: 'g',
              tag: 'rice',
              estimatedVnd: 10000,
            ),
          ],
          steps: ['Bước 1', 'Bước 2', 'Bước 3'],
        );

        const nonPantryRecipe = SmartRecipe(
          id: 'non-pantry',
          name: 'Bò xào bông cải gạo lứt',
          meals: ['lunch'],
          caloriesPerServing: 480,
          baseCostVnd: 40000,
          requiredAppliances: ['stove'],
          diets: ['none'],
          vibes: ['family'],
          ingredientTags: ['beef', 'broccoli', 'brown_rice'],
          ingredients: [
            RecipeIngredient(
              name: 'Thịt bò',
              amountPerAdult: 150,
              unit: 'g',
              tag: 'beef',
              estimatedVnd: 20000,
            ),
            RecipeIngredient(
              name: 'Bông cải xanh',
              amountPerAdult: 100,
              unit: 'g',
              tag: 'broccoli',
              estimatedVnd: 10000,
            ),
            RecipeIngredient(
              name: 'Gạo lứt',
              amountPerAdult: 100,
              unit: 'g',
              tag: 'brown_rice',
              estimatedVnd: 10000,
            ),
          ],
          steps: ['Bước 1', 'Bước 2', 'Bước 3'],
        );

        const profile = MealPlannerProfile(
          pantryIngredients: ['chicken', 'egg', 'tomato', 'rice'],
          vibes: ['family'],
          budgetVnd: 500000,
        );

        final matchScore = SmartMealPlannerEngine.scoreRecipe(
          recipe: pantryMatchRecipe,
          profile: profile,
          mealType: 'lunch',
        );
        final nonMatchScore = SmartMealPlannerEngine.scoreRecipe(
          recipe: nonPantryRecipe,
          profile: profile,
          mealType: 'lunch',
        );
        expect(matchScore, greaterThan(nonMatchScore));

        final chickenCatalogRecipe = catalog.firstWhere(
          (r) => r.allIngredientTags.contains('chicken'),
        );
        const noPantryProfile = MealPlannerProfile(pantryIngredients: []);
        const withPantryProfile = MealPlannerProfile(
          pantryIngredients: ['chicken', 'egg', 'tomato', 'rice'],
        );
        expect(
          SmartMealPlannerEngine.scoreRecipe(
            recipe: chickenCatalogRecipe,
            profile: withPantryProfile,
            mealType: chickenCatalogRecipe.meals.first,
          ),
          greaterThan(
            SmartMealPlannerEngine.scoreRecipe(
              recipe: chickenCatalogRecipe,
              profile: noPantryProfile,
              mealType: chickenCatalogRecipe.meals.first,
            ),
          ),
        );
      },
    );

    test(
      'generated plan uses pantry items and excludes them 100% from toBuyItems',
      () {
        const pantry = ['chicken', 'egg', 'tomato', 'rice'];
        final profile = MealPlannerProfile(
          appliances: kApplianceOptions.map((o) => o.id).toList(),
          pantryIngredients: pantry,
          budgetVnd: 700000,
        );

        final plan = SmartMealPlannerEngine.generate(
          catalog: catalog,
          profile: profile,
        );

        expect(plan.distinctPantryIngredientsUsed, greaterThan(0));
        expect(plan.savedByPantryVnd, greaterThan(0));
        expect(plan.pantryUsedItems, isNotEmpty);

        for (final pantryItem in plan.pantryUsedItems) {
          expect(pantryItem.inPantry, isTrue);
          expect(pantry, contains(pantryItem.tag));
          expect(pantryItem.estimatedCostVnd, 0);
          expect(pantryItem.grossEstimatedCostVnd, greaterThan(0));
        }

        for (final buyItem in plan.toBuyItems) {
          expect(buyItem.inPantry, isFalse);
          expect(pantry, isNot(contains(buyItem.tag)));
          expect(buyItem.estimatedCostVnd, greaterThan(0));
        }

        final toBuyKeys = plan.toBuyItems.map((i) => i.key).toSet();
        final pantryKeys = plan.pantryUsedItems.map((i) => i.key).toSet();
        expect(toBuyKeys.intersection(pantryKeys), isEmpty);

        final sumToBuy = plan.toBuyItems.fold<int>(
          0,
          (sum, item) => sum + item.estimatedCostVnd,
        );
        expect(plan.totalNetShoppingCostVnd, sumToBuy);
        final item = plan.toBuyItems.first;
        final export = GroceryExport(plan,{item.key});
        expect(export.text,contains('☑ ${item.name} · ${item.formattedAmount}'));
        expect(export.csv,contains('Đã mua'));
        expect(export.csv.split('\r\n'),hasLength(plan.toBuyItems.length+2));
        expect(
          plan.totalGrossCostVnd,
          plan.totalNetShoppingCostVnd + plan.savedByPantryVnd,
        );
      },
    );
  });

  group('4. Portion Scaling, Price Multipliers, Budget & No Consecutive Repeat', () {
    test(
      'servingMultiplier equals adults + 0.6 * children and scales grocery amounts linearly by 3.2',
      () {
        const singleProfile = MealPlannerProfile(
          adults: 1,
          children: 0,
          selectedDays: [1],
          selectedMeals: ['breakfast', 'lunch', 'dinner'],
          budgetVnd: 1000000,
        );
        const familyProfile = MealPlannerProfile(
          adults: 2,
          children: 2,
          selectedDays: [1],
          selectedMeals: ['breakfast', 'lunch', 'dinner'],
          budgetVnd: 1000000,
        );

        expect(singleProfile.servingMultiplier, closeTo(1.0, 1e-9));
        expect(familyProfile.servingMultiplier, closeTo(3.2, 1e-9));

        final breakfast =
            catalog.firstWhere((r) => r.meals.contains('breakfast'));
        final lunch = catalog.firstWhere(
          (r) => r.id != breakfast.id && r.meals.contains('lunch'),
        );
        final dinner = catalog.firstWhere(
          (r) =>
              r.id != breakfast.id &&
              r.id != lunch.id &&
              r.meals.contains('dinner'),
        );
        final deterministicCatalog = [breakfast, lunch, dinner];

        final plan10 = SmartMealPlannerEngine.generate(
          catalog: deterministicCatalog,
          profile: singleProfile.copyWith(
            appliances: kApplianceOptions.map((o) => o.id).toList(),
          ),
        );
        final plan32 = SmartMealPlannerEngine.generate(
          catalog: deterministicCatalog,
          profile: familyProfile.copyWith(
            appliances: kApplianceOptions.map((o) => o.id).toList(),
          ),
        );

        expect(plan10.toBuyItems.length, plan32.toBuyItems.length);
        final map10 = {for (final item in plan10.toBuyItems) item.key: item};
        for (final item32 in plan32.toBuyItems) {
          final item10 = map10[item32.key];
          expect(item10, isNotNull);
          expect(
            item32.totalAmount,
            closeTo(item10!.totalAmount * 3.2, 1e-6),
            reason: 'Ingredient ${item32.key} should scale linearly by 3.2x',
          );
        }
      },
    );

    test(
      'shopping channel priceMultiplier increases cost from traditional_market to supermarket and convenience_store',
      () {
        const marketProfile = MealPlannerProfile(
          shoppingChannels: ['traditional_market'],
          selectedDays: [1],
          selectedMeals: ['breakfast', 'lunch', 'dinner'],
          budgetVnd: 1000000,
        );
        const supermarketProfile = MealPlannerProfile(
          shoppingChannels: ['supermarket'],
          selectedDays: [1],
          selectedMeals: ['breakfast', 'lunch', 'dinner'],
          budgetVnd: 1000000,
        );
        const convenienceProfile = MealPlannerProfile(
          shoppingChannels: ['convenience_store'],
          selectedDays: [1],
          selectedMeals: ['breakfast', 'lunch', 'dinner'],
          budgetVnd: 1000000,
        );

        expect(marketProfile.priceMultiplier, closeTo(1.00, 1e-9));
        expect(supermarketProfile.priceMultiplier, closeTo(1.15, 1e-9));
        expect(convenienceProfile.priceMultiplier, closeTo(1.28, 1e-9));

        final breakfast =
            catalog.firstWhere((r) => r.meals.contains('breakfast'));
        final lunch = catalog.firstWhere(
          (r) => r.id != breakfast.id && r.meals.contains('lunch'),
        );
        final dinner = catalog.firstWhere(
          (r) =>
              r.id != breakfast.id &&
              r.id != lunch.id &&
              r.meals.contains('dinner'),
        );
        final fixedDays = [
          PlannedDayMeals(
            dayOfWeek: 1,
            meals: [
              PlannedMealSlot(
                dayOfWeek: 1,
                mealType: 'breakfast',
                recipe: breakfast,
                scaledGrossCostVnd: breakfast.grossCostForProfile(marketProfile),
                scaledNetCostVnd:
                    breakfast.netShoppingCostForProfile(marketProfile),
                matchedPantryTags: const [],
              ),
              PlannedMealSlot(
                dayOfWeek: 1,
                mealType: 'lunch',
                recipe: lunch,
                scaledGrossCostVnd: lunch.grossCostForProfile(marketProfile),
                scaledNetCostVnd:
                    lunch.netShoppingCostForProfile(marketProfile),
                matchedPantryTags: const [],
              ),
              PlannedMealSlot(
                dayOfWeek: 1,
                mealType: 'dinner',
                recipe: dinner,
                scaledGrossCostVnd: dinner.grossCostForProfile(marketProfile),
                scaledNetCostVnd:
                    dinner.netShoppingCostForProfile(marketProfile),
                matchedPantryTags: const [],
              ),
            ],
          ),
        ];

        final marketGrocery = SmartMealPlannerEngine.buildGroceryLists(
          days: fixedDays,
          profile: marketProfile,
        );
        final superGrocery = SmartMealPlannerEngine.buildGroceryLists(
          days: fixedDays,
          profile: supermarketProfile,
        );
        final convGrocery = SmartMealPlannerEngine.buildGroceryLists(
          days: fixedDays,
          profile: convenienceProfile,
        );

        expect(superGrocery.netCostVnd, greaterThan(marketGrocery.netCostVnd));
        expect(convGrocery.netCostVnd, greaterThan(superGrocery.netCostVnd));
        expect(
          superGrocery.netCostVnd / marketGrocery.netCostVnd,
          closeTo(1.15, 0.02),
        );
        expect(
          convGrocery.netCostVnd / marketGrocery.netCostVnd,
          closeTo(1.28, 0.02),
        );
      },
    );

    test('averageBudgetPerMealVnd and budget overage notice work accurately', () {
      const budgetProfile = MealPlannerProfile(
        adults: 1,
        children: 0,
        selectedDays: [1, 2, 3, 4, 5, 6, 7],
        selectedMeals: ['breakfast', 'lunch', 'dinner'],
        budgetVnd: 210000,
      );
      expect(budgetProfile.totalPlannedMeals, 21);
      expect(budgetProfile.averageBudgetPerMealVnd, 10000);
      expect(budgetProfile.averageBudgetPerPersonMealVnd, 10000);

      final lowBudgetProfile = MealPlannerProfile(
        adults: 2,
        children: 0,
        appliances: kApplianceOptions.map((o) => o.id).toList(),
        selectedDays: const [1, 2, 3, 4, 5, 6, 7],
        selectedMeals: const ['breakfast', 'lunch', 'dinner'],
        budgetVnd: 50000,
      );
      final plan = SmartMealPlannerEngine.generate(
        catalog: catalog,
        profile: lowBudgetProfile,
      );
      expect(plan.totalNetShoppingCostVnd, greaterThan(50000));
      expect(
        plan.relaxationNotices.any((n) => n.contains('vượt ngân sách')),
        isTrue,
      );
    });

    test(
      'avoids consecutive-day and same-day recipe repeats when catalog has enough recipes',
      () {
        final profile = MealPlannerProfile(
          appliances: kApplianceOptions.map((o) => o.id).toList(),
          diet: 'none',
          selectedDays: const [1, 2, 3, 4, 5, 6, 7],
          selectedMeals: const ['breakfast', 'lunch', 'dinner'],
          budgetVnd: 1500000,
        );
        final plan = SmartMealPlannerEngine.generate(
          catalog: catalog,
          profile: profile,
        );

        expect(plan.days.length, 7);
        for (var i = 0; i < plan.days.length; i++) {
          final dayIds = plan.days[i].meals.map((m) => m.recipe.id).toList();
          expect(dayIds.length, 3);
          expect(
            dayIds.toSet().length,
            3,
            reason:
                'Day ${plan.days[i].dayOfWeek} must not repeat a dish on the same day',
          );
          if (i > 0) {
            final prevIds =
                plan.days[i - 1].meals.map((m) => m.recipe.id).toSet();
            expect(
              dayIds.toSet().intersection(prevIds),
              isEmpty,
              reason:
                  'Day ${plan.days[i].dayOfWeek} repeated a dish from day ${plan.days[i - 1].dayOfWeek}',
            );
          }
        }
      },
    );
  });

  group('5. SQLite nutrition_kv + Cloud Firestore Sync + meal_entries Logging', () {
    setUpAll(() {
      sqfliteFfiInit();
    });

    setUp(() {
      SharedPreferences.setMockInitialValues({});
    });

    tearDown(() async {
      await AppDatabase.instance.close();
    });

    test(
      'persists 8-step profile to nutrition_kv + cloud, restores losslessly, swaps meals, and logs meal_entries',
      () async {
        final db = await AppDatabase.instance.openCustom(
          factory: databaseFactoryFfi,
        );
        for (final table in [
          NutritionTables.tableMealEntries,
          NutritionTables.tableMealCombos,
          NutritionTables.tableWaterLogs,
          NutritionTables.tableKv,
          NutritionTables.tableDeletions,
        ]) {
          await db.delete(table);
        }

        final cloud = _FakeNutritionCloud();
        final store = await SqfliteNutritionStore.open(db, cloud: cloud);
        final repo = NutritionRepository(store: store, kv: store);
        await repo.loadDay(userId: 'u-smart-1', calorieGoal: 2000);

        const fullProfile = MealPlannerProfile(
          shoppingChannels: ['supermarket', 'organic_market'],
          adults: 2,
          children: 1,
          selectedMeals: ['breakfast', 'lunch', 'dinner', 'snack'],
          selectedDays: [1, 2, 3, 4, 5],
          appliances: ['stove', 'air_fryer', 'no_cook'],
          diet: 'eat_clean',
          vibes: ['high_protein', 'fresh'],
          hasCalorieGoal: true,
          dailyCalorieTarget: 1850,
          allergens: ['peanut', 'shellfish'],
          dislikedIngredients: ['bitter_melon', 'onion'],
          pantryIngredients: ['chicken', 'egg', 'tomato'],
          budgetVnd: 650000,
        );

        await repo.saveMealPlannerProfile(fullProfile, userId: 'u-smart-1');
        await Future<void>.delayed(Duration.zero);

        expect(repo.mealPlannerProfile, isNotNull);
        expect(repo.mealPlannerProfile!.userId, 'u-smart-1');

        final kvRows = await db.query(NutritionTables.tableKv);
        final kvMap = {
          for (final row in kvRows) row['k'] as String: row['v'] as String,
        };
        expect(kvMap.containsKey('hf_meal_planner_profile_v1'), isFalse);
        expect(
          kvMap.containsKey('hf_meal_planner_profile_v1_u-smart-1'),
          isTrue,
        );

        expect(
          cloud.docs['u-smart-1/nutrition_kv']
              ?.containsKey('hf_meal_planner_profile_v1_u-smart-1'),
          isTrue,
        );

        // Re-open fresh repository against the same SqfliteNutritionStore.
        final reopenedStore = await SqfliteNutritionStore.open(db, cloud: cloud);
        final freshRepo = NutritionRepository(
          store: reopenedStore,
          kv: reopenedStore,
        );
        final restored = freshRepo.loadMealPlannerProfile(userId: 'u-smart-1');
        expect(restored, isNotNull);
        expect(restored!.shoppingChannels, fullProfile.shoppingChannels);
        expect(restored.adults, fullProfile.adults);
        expect(restored.children, fullProfile.children);
        expect(restored.selectedMeals, fullProfile.selectedMeals);
        expect(restored.selectedDays, fullProfile.selectedDays);
        expect(restored.appliances, fullProfile.appliances);
        expect(restored.diet, fullProfile.diet);
        expect(restored.vibes, fullProfile.vibes);
        expect(restored.hasCalorieGoal, fullProfile.hasCalorieGoal);
        expect(restored.dailyCalorieTarget, fullProfile.dailyCalorieTarget);
        expect(restored.allergens, fullProfile.allergens);
        expect(restored.dislikedIngredients, fullProfile.dislikedIngredients);
        expect(restored.pantryIngredients, fullProfile.pantryIngredients);
        expect(restored.budgetVnd, fullProfile.budgetVnd);
        expect(restored.userId, 'u-smart-1');

        // Generate a plan, find alternatives, and replace a meal.
        final plan = SmartMealPlannerEngine.generate(
          catalog: catalog,
          profile: restored,
        );
        final targetSlot = plan.days.first.meals.first;
        final alternatives = SmartMealPlannerEngine.alternativesFor(
          catalog: catalog,
          currentPlan: plan,
          dayOfWeek: targetSlot.dayOfWeek,
          mealType: targetSlot.mealType,
        );
        expect(alternatives, isNotEmpty);

        final replacement = alternatives.first;
        final swappedPlan = SmartMealPlannerEngine.replaceMeal(
          plan: plan,
          dayOfWeek: targetSlot.dayOfWeek,
          mealType: targetSlot.mealType,
          newRecipe: replacement,
        );
        final updatedSlot = swappedPlan.days.first.meals.first;
        expect(updatedSlot.recipe.id, replacement.id);

        final expectedNetCost = swappedPlan.toBuyItems.fold<int>(
          0,
          (sum, item) => sum + item.estimatedCostVnd,
        );
        expect(swappedPlan.totalNetShoppingCostVnd, expectedNetCost);
        expect(
          swappedPlan.totalGrossCostVnd,
          swappedPlan.totalNetShoppingCostVnd + swappedPlan.savedByPantryVnd,
        );

        // Log swapped planned dish to today's diary via addFood.
        await freshRepo.loadDay(userId: 'u-smart-1', calorieGoal: 2000);
        final beforeCalories = freshRepo.summary.calories;
        await freshRepo.addFood(
          userId: 'u-smart-1',
          food: updatedSlot.recipe.toFoodItem(),
          slot: updatedSlot.mealSlot,
          calorieGoal: 2000,
        );
        await Future<void>.delayed(Duration.zero);

        expect(
          freshRepo.summary.calories,
          beforeCalories + updatedSlot.recipe.caloriesPerServing,
        );

        final entryRows = await db.query(
          NutritionTables.tableMealEntries,
          where: 'user_id = ?',
          whereArgs: ['u-smart-1'],
        );
        expect(
          entryRows.any((r) => r['food_id'] == 'smart-${updatedSlot.recipe.id}'),
          isTrue,
        );
        expect(cloud.docs['u-smart-1/meal_entries'], isNotEmpty);
        expect(
          cloud.docs['u-smart-1/meal_entries']!.values.any(
            (doc) => doc['food_id'] == 'smart-${updatedSlot.recipe.id}',
          ),
          isTrue,
        );
      },
    );
  });

  test('Each catalog recipe has its own tile on a bundled sheet', () {
    final tiles = catalog.map((r) => RecipeThumbnail.tileFor(r.id)).toSet();
    expect(tiles, isNot(contains(null)));
    expect(tiles, hasLength(catalog.length));
    for (final tile in tiles) {
      expect(
        File('assets/images/food/recipes_${tile! ~/ 16 + 1}.jpg').existsSync(),
        isTrue,
      );
    }
  });

  group('6. Widget Smoke Tests (Wizard 8 Steps & Result Screen 2 Tabs)', () {
    setUp(() {
      AuthRepository.simulatedLatency = Duration.zero;
      SharedPreferences.setMockInitialValues({});
    });

    tearDown(() {
      AuthRepository.simulatedLatency = const Duration(milliseconds: 450);
    });

    Future<({AuthRepository auth, AppData appData})> createSignedInScope() async {
      final auth = AuthRepository();
      await auth.login(
        email: InMemoryAccountStore.demoEmail,
        password: InMemoryAccountStore.demoPassword,
      );
      final appData = AppData();
      await appData.nutrition.loadDay(
        userId: auth.currentUser!.id,
        calorieGoal: auth.currentUser!.dailyCalorieGoal,
      );
      return (auth: auth, appData: appData);
    }

    testWidgets(
      'MealPlannerWizardScreen renders Bước 1 / 8, Step 5 ApplianceGridCard grid, and Step 8 CTA without overflow',
      (tester) async {
        tester.view.physicalSize = const Size(480, 960);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final scope = await createSignedInScope();
        addTearDown(() {
          scope.auth.dispose();
          scope.appData.dispose();
        });

        await tester.pumpWidget(
          AuthScope(
            repository: scope.auth,
            child: AppScope(
              data: scope.appData,
              child: MaterialApp(
                theme: AppTheme.lightTheme,
                home: const MealPlannerWizardScreen(),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Bước 1 / 8'), findsOneWidget);
        expect(tester.takeException(), isNull);

        await tester.tap(find.text('Tiếp theo'));
        await tester.pumpAndSettle();
        expect(find.byType(Ink), findsWidgets);
        await tester.tap(find.text('Bữa sáng'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Tiếp theo'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Cơm nhà'));
        await tester.tap(find.text('Tiếp theo'));
        await tester.pumpAndSettle();
        expect(find.text('Chế độ ăn của bạn?'), findsOneWidget);
        // Jump to Step 5 via quick step pill and verify all 7 visual ApplianceGridCard widgets.
        await tester.tap(find.byKey(const ValueKey('wizard_step_pill_4')));
        await tester.pumpAndSettle();

        expect(find.text('Bước 5 / 8'), findsOneWidget);
        expect(find.byType(ApplianceGridCard), findsNWidgets(7));
        for (final option in kApplianceOptions) {
          expect(find.text(option.label), findsOneWidget);
        }
        expect(tester.takeException(), isNull);

        // Step sequentially from Step 5 to Step 8 via "Tiếp theo".
        for (var step = 5; step < 8; step++) {
          await tester.tap(find.text('Tiếp theo'));
          await tester.pumpAndSettle();
        }

        expect(find.text('Bước 8 / 8'), findsOneWidget);
        expect(find.text('Tạo thực đơn'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'MealPlanResultScreen displays 2 tabs, Edit button, logs meal calories, and renders grocery sections',
      (tester) async {
        tester.view.physicalSize = const Size(480, 960);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final scope = await createSignedInScope();
        addTearDown(() {
          scope.auth.dispose();
          scope.appData.dispose();
        });

        final profile = MealPlannerProfile(
          adults: 2,
          children: 1,
          appliances: kApplianceOptions.map((o) => o.id).toList(),
          pantryIngredients: const ['chicken', 'egg', 'tomato', 'rice'],
          selectedDays: const [1, 2],
          selectedMeals: const ['breakfast', 'lunch', 'dinner'],
          budgetVnd: 450000,
        );
        final plan = SmartMealPlannerEngine.generate(
          catalog: catalog,
          profile: profile,
        );

        await tester.pumpWidget(
          AuthScope(
            repository: scope.auth,
            child: AppScope(
              data: scope.appData,
              child: MaterialApp(
                theme: AppTheme.lightTheme,
                home: MealPlanResultScreen(
                  initialPlan: plan,
                  initialProfile: profile,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(RecipeThumbnail), findsWidgets);
        expect(find.text('Hiệu quả tiết kiệm chi phí'), findsNothing);
        await tester.tap(find.text('Chi tiết'));
        await tester.pumpAndSettle();
        expect(find.text('Hiệu quả tiết kiệm chi phí'), findsOneWidget);
        Navigator.of(tester.element(find.text('Chi tiết thực đơn'))).pop();
        await tester.pumpAndSettle();
        expect(find.text('Thực đơn'), findsOneWidget);
        expect(find.text('Đi chợ'), findsOneWidget);
        expect(find.byTooltip('Chỉnh sửa sở thích'), findsOneWidget);
        expect(tester.takeException(), isNull);

        final verticalScrollable = find.descendant(
          of: find.byType(TabBarView),
          matching: find.byWidgetPredicate(
            (w) => w is Scrollable && w.axis == Axis.vertical,
          ),
        );

        final firstLogBtn = find.text('Ghi nhật ký').first;
        await tester.scrollUntilVisible(
          firstLogBtn,
          200,
          scrollable: verticalScrollable.first,
        );
        await tester.pumpAndSettle();

        final beforeCalories = scope.appData.nutrition.summary.calories;
        final expectedAddedCalories =
            plan.days.first.meals.first.recipe.caloriesPerServing;
        await tester.tap(firstLogBtn);
        await tester.pumpAndSettle();

        expect(
          scope.appData.nutrition.summary.calories,
          beforeCalories + expectedAddedCalories,
        );
        expect(tester.takeException(), isNull);

        // Switch to Tab 2 ("Danh sách đi chợ thông minh") and verify both sections.
        await tester.tap(find.text('Đi chợ'));
        await tester.pumpAndSettle();

        expect(
          find.text('Cần mua thêm (${plan.toBuyItems.length})'),
          findsOneWidget,
        );
        expect(find.text('Chia sẻ'), findsOneWidget);
        expect(find.text('Xuất CSV'), findsOneWidget);
        final pantryHeading = find.textContaining('Đã có trong bếp');
        await tester.scrollUntilVisible(
          pantryHeading,
          250,
          scrollable: verticalScrollable.first,
        );
        await tester.pumpAndSettle();
        expect(pantryHeading, findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
