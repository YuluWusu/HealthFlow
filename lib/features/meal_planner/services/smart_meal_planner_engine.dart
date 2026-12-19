import 'dart:math' as math;

import '../../../services/cross_module_intelligence.dart';
import '../models/generated_meal_plan.dart';
import '../models/meal_planner_constants.dart';
import '../models/meal_planner_profile.dart';
import '../models/smart_recipe.dart';

/// Bộ lọc an toàn, chấm điểm và lập thực đơn thông minh từ danh mục công thức.
class SmartMealPlannerEngine {
  SmartMealPlannerEngine._();

  static const List<String> _canonicalMealOrder = [
    'breakfast',
    'lunch',
    'dinner',
    'snack',
  ];

  static const Map<String, double> _mealCalorieWeights = {
    'breakfast': 0.25,
    'lunch': 0.35,
    'dinner': 0.30,
    'snack': 0.10,
  };

  static const Map<String, Set<String>> _allergenBlockedTags = {
    'seafood': {'fish', 'shrimp', 'shrimp_paste'},
    'shellfish': {'shrimp', 'shrimp_paste'},
    'peanut': {'peanut'},
    'dairy': {'milk', 'yogurt', 'cheese'},
    'egg': {'egg'},
    'soy': {'tofu', 'edamame'},
    'sesame': {'sesame'},
    'gluten': {'bread'},
  };

  static const Set<String> _veganForbiddenTags = {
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

  static const Set<String> _veganForbiddenAllergens = {
    'egg',
    'dairy',
    'seafood',
    'shellfish',
  };

  static const Set<String> _vegetarianForbiddenTags = {
    'chicken',
    'pork',
    'beef',
    'fish',
    'shrimp',
    'offal',
    'shrimp_paste',
  };

  static const Set<String> _vegetarianForbiddenAllergens = {
    'seafood',
    'shellfish',
  };

  static const String _budgetNoticePrefix = 'Tổng chi phí mua sắm dự kiến';

  static const List<String> _lowSodiumKeywords = [
    'hấp',
    'luộc',
    'thanh đạm',
    'salad',
    'gỏi',
    'áp chảo',
    'ít muối',
    'nhạt',
    'canh rau',
    'cháo',
  ];

  static const List<String> _highSodiumKeywords = [
    'chiên',
    'rán',
    'kho mặn',
    'kho tiêu',
    'mắm',
    'xào mặn',
    'lạp xưởng',
    'xúc xích',
    'rim',
    'muối',
  ];

  static const Set<String> _highSodiumTags = {
    'shrimp_paste',
    'sausage',
    'fish_sauce',
  };

  static const List<String> _highSugarKeywords = [
    'chè',
    'trà sữa',
    'bánh ngọt',
    'mật ong',
    'sữa đặc',
    'caramel',
    'sirô',
    'ngọt',
  ];

  /// Các nhãn định hướng sức khỏe/tập luyện cho [recipe] dựa trên [holistic].
  static List<String> holisticTagsFor(
    SmartRecipe recipe,
    HolisticProfileSnapshot? holistic,
  ) {
    if (holistic == null) return const [];
    final tags = <String>[];
    final constraints = holistic.nutritionConstraints;
    if (constraints.lowSodiumPriority && _isLowSodiumFriendly(recipe)) {
      tags.add('Tốt cho huyết áp');
    }
    if (constraints.lowSugarPriority && _isLowSugarFriendly(recipe)) {
      tags.add('Kiểm soát đường huyết');
    }
    if (holistic.postWorkoutAdvice.proteinBoostGrams > 0 &&
        _isHighProteinRecovery(recipe)) {
      tags.add('Giàu đạm phục hồi');
    }
    return List<String>.unmodifiable(tags);
  }

  static bool _isHighSodiumSalty(SmartRecipe recipe) {
    final text = '${recipe.name} ${recipe.description}'.toLowerCase();
    if (_highSodiumKeywords.any(text.contains)) return true;
    return recipe.allIngredientTags.any(_highSodiumTags.contains);
  }

  static bool _isLowSodiumFriendly(SmartRecipe recipe) {
    if (_isHighSodiumSalty(recipe)) return false;
    if (recipe.diets.contains('eat_clean') ||
        recipe.diets.contains('mediterranean') ||
        recipe.vibes.contains('fresh')) {
      return true;
    }
    final text = '${recipe.name} ${recipe.description}'.toLowerCase();
    return _lowSodiumKeywords.any(text.contains);
  }

  static bool _isHighSugarRisk(SmartRecipe recipe) {
    final text = '${recipe.name} ${recipe.description}'.toLowerCase();
    if (_highSugarKeywords.any(text.contains)) return true;
    return recipe.carbs > 65.0 && recipe.fiber < 3.0;
  }

  static bool _isLowSugarFriendly(SmartRecipe recipe) {
    if (_isHighSugarRisk(recipe)) return false;
    return recipe.fiber >= 4.0 ||
        recipe.diets.contains('low_carb') ||
        recipe.diets.contains('keto') ||
        recipe.diets.contains('eat_clean') ||
        (recipe.carbs <= 35.0 && recipe.fiber >= 3.0);
  }

  static bool _isHighProteinRecovery(SmartRecipe recipe) =>
      recipe.protein >= 24.0 || recipe.vibes.contains('high_protein');

  static List<String> _buildHolisticHighlights(
    HolisticProfileSnapshot? holistic,
  ) {
    if (holistic == null) return const [];
    final list = <String>[];
    final post = holistic.postWorkoutAdvice;
    final constraints = holistic.nutritionConstraints;

    if (post.proteinBoostGrams > 0) {
      list.add(
        'Đã ưu tiên món giàu đạm phục hồi sau buổi tập ${post.dominantWorkoutType} hôm nay (+${post.proteinBoostGrams}g đạm).',
      );
    }
    if (constraints.lowSodiumPriority) {
      list.add(
        'Đã ưu tiên món thanh đạm, ít muối (tốt cho huyết áp, mục tiêu Natri <= ${constraints.sodiumLimitMg} mg/ngày).',
      );
    }
    if (constraints.lowSugarPriority) {
      list.add(
        'Đã ưu tiên món giàu chất xơ, ít đường hỗ trợ kiểm soát đường huyết.',
      );
    }
    return List<String>.unmodifiable(list);
  }

  /// Kiểm tra công thức có thỏa mãn toàn bộ điều kiện cứng (dị ứng, nguyên liệu
  /// không thích, chế độ ăn và thiết bị bếp sẵn có) hay không.
  static bool passesHardFilter(
    SmartRecipe recipe,
    MealPlannerProfile profile,
  ) {
    final recipeAllergens = recipe.allergens.toSet();
    final recipeTags = recipe.allIngredientTags;

    // 1. Dị ứng thực phẩm.
    for (final allergen in profile.allergens) {
      if (recipeAllergens.contains(allergen)) return false;
      if (allergen == 'seafood' && recipeAllergens.contains('shellfish')) {
        return false;
      }
      final blockedTags = _allergenBlockedTags[allergen];
      if (blockedTags != null && recipeTags.any(blockedTags.contains)) {
        return false;
      }
    }

    // 2. Nguyên liệu người dùng không thích.
    if (profile.dislikedIngredients.isNotEmpty) {
      final disliked = profile.dislikedIngredients.toSet();
      if (recipeTags.any(disliked.contains)) return false;
    }

    // 3. Chế độ ăn & bảo vệ nghiêm ngặt cho thuần chay / ăn chay.
    final diet = profile.diet;
    if (diet != 'none' && diet.isNotEmpty) {
      if (!recipe.diets.contains(diet)) return false;
    }
    if (diet == 'vegan') {
      if (recipeTags.any(_veganForbiddenTags.contains)) return false;
      if (recipeAllergens.any(_veganForbiddenAllergens.contains)) return false;
    } else if (diet == 'vegetarian') {
      if (recipeTags.any(_vegetarianForbiddenTags.contains)) return false;
      if (recipeAllergens.any(_vegetarianForbiddenAllergens.contains)) {
        return false;
      }
    }

    // 4. Thiết bị bếp cần thiết.
    final availableAppliances = profile.appliances.isEmpty
        ? const {'no_cook'}
        : profile.appliances.toSet();
    for (final required in recipe.requiredAppliances) {
      if (required == 'no_cook') continue;
      if (!availableAppliances.contains(required)) return false;
    }

    return true;
  }

  /// Chấm điểm mức độ phù hợp của [recipe] cho buổi [mealType] theo hồ sơ và
  /// lịch sử món đã chọn để tối ưu nguyên liệu tủ lạnh và tránh lặp món.
  static double scoreRecipe({
    required SmartRecipe recipe,
    required MealPlannerProfile profile,
    required String mealType,
    Set<String> previousDayRecipeIds = const {},
    Set<String> sameDayRecipeIds = const {},
    Map<String, int> weeklyUsageCounts = const {},
    HolisticProfileSnapshot? holistic,
  }) {
    var score = 0.0;

    // Phù hợp đúng buổi ăn.
    score += recipe.meals.contains(mealType) ? 20.0 : -30.0;

    // Ưu tiên mạnh tận dụng nguyên liệu có sẵn trong tủ lạnh.
    final matchedPantry = recipe.matchedPantryTags(profile.pantryIngredients);
    score += matchedPantry.length * 38.0;

    final allTags = recipe.allIngredientTags;
    if (allTags.isNotEmpty && matchedPantry.isNotEmpty) {
      final coverage = matchedPantry.length / allTags.length;
      score += coverage * 24.0;
      if (coverage >= 0.5) score += 12.0;
    }

    final grossCost = recipe.grossCostForProfile(profile);
    final netCost = recipe.netShoppingCostForProfile(profile);
    final saved = math.max(0, grossCost - netCost);
    if (saved > 0) {
      score += (saved / 1000.0).clamp(0.0, 20.0);
    }

    // Phù hợp phong cách ăn uống (vibes).
    if (profile.vibes.isNotEmpty) {
      final profileVibes = profile.vibes.toSet();
      final matchedVibes = recipe.vibes.where(profileVibes.contains).length;
      score += matchedVibes * 22.0;
      if (profileVibes.contains('quick_easy') && recipe.totalMinutes <= 20) {
        score += 15.0;
      }
    }

    // Ngân sách mỗi bữa và kênh mua sắm.
    final targetMealBudget = profile.averageBudgetPerMealVnd;
    if (profile.budgetVnd > 0 && targetMealBudget > 0) {
      if (netCost <= targetMealBudget) {
        final savingsRatio = 1.0 - (netCost / targetMealBudget);
        score += 18.0 + savingsRatio * 12.0;
        if (profile.vibes.contains('budget')) {
          score += 8.0;
        }
      } else {
        final overRatio = (netCost - targetMealBudget) / targetMealBudget;
        score -= 28.0 * overRatio.clamp(0.0, 3.0);
      }
    }

    if (profile.shoppingChannels.contains('convenience_store') &&
        (recipe.totalMinutes <= 20 ||
            recipe.difficulty == 'easy' ||
            recipe.ingredients.length <= 5)) {
      score += 8.0;
    }
    if (profile.shoppingChannels.contains('organic_market') &&
        (recipe.vibes.contains('fresh') ||
            recipe.diets.contains('eat_clean') ||
            recipe.diets.contains('mediterranean'))) {
      score += 8.0;
    }
    if (profile.shoppingChannels.contains('traditional_market') &&
        (recipe.vibes.contains('family') || recipe.vibes.contains('budget'))) {
      score += 4.0;
    }
    if (profile.shoppingChannels.contains('supermarket') &&
        (recipe.vibes.contains('high_protein') ||
            recipe.diets.contains('eat_clean'))) {
      score += 4.0;
    }

    // Mục tiêu calo theo tỷ trọng từng buổi ăn.
    if (profile.hasCalorieGoal && profile.dailyCalorieTarget > 0) {
      final targetCalories = _targetCaloriesForMeal(profile, mealType);
      final denom = math.max(100.0, targetCalories);
      final diffRatio = (recipe.caloriesPerServing - targetCalories).abs() / denom;
      if (diffRatio <= 0.25) {
        score += 35.0 * (1.0 - diffRatio);
      } else {
        score += (15.0 - 40.0 * diffRatio).clamp(-45.0, 15.0);
      }
    }

    // Điều chỉnh theo ngữ cảnh liên thông Sức khỏe – Tập luyện.
    if (holistic != null) {
      final constraints = holistic.nutritionConstraints;
      if (constraints.lowSodiumPriority) {
        if (_isLowSodiumFriendly(recipe)) {
          score += 28.0;
        } else if (_isHighSodiumSalty(recipe)) {
          score -= 32.0;
        }
      }
      if (constraints.lowSugarPriority) {
        if (_isLowSugarFriendly(recipe)) {
          score += 26.0;
        } else if (_isHighSugarRisk(recipe)) {
          score -= 28.0;
        }
      }
      final postWorkout = holistic.postWorkoutAdvice;
      if (postWorkout.proteinBoostGrams > 0 && _isHighProteinRecovery(recipe)) {
        score += (postWorkout.isStrengthOrSkillFocused && recipe.protein >= 28.0)
            ? 30.0
            : 24.0;
      }
    }

    // Phạt mạnh lặp món liên tiếp hoặc nhiều lần trong tuần.
    if (previousDayRecipeIds.contains(recipe.id)) {
      score -= 500.0;
    }
    if (sameDayRecipeIds.contains(recipe.id)) {
      score -= 800.0;
    }
    final weeklyCount = weeklyUsageCounts[recipe.id] ?? 0;
    if (weeklyCount > 0) {
      score -= 120.0 * weeklyCount;
    }

    return score;
  }

  /// Sinh thực đơn cả tuần và danh sách mua sắm dựa trên [catalog] và [profile].
  static GeneratedMealPlan generate({
    required List<SmartRecipe> catalog,
    required MealPlannerProfile profile,
    HolisticProfileSnapshot? holistic,
  }) {
    final holisticHighlights = _buildHolisticHighlights(holistic);
    final daysToPlan = _normalizedDays(profile.selectedDays);
    final mealsToPlan = _normalizedMeals(profile.selectedMeals);
    final hardPool = catalog.where((r) => passesHardFilter(r, profile)).toList();

    if (hardPool.isEmpty) {
      return GeneratedMealPlan(
        profile: profile,
        days: [
          for (final d in daysToPlan) PlannedDayMeals(dayOfWeek: d, meals: const []),
        ],
        toBuyItems: const [],
        pantryUsedItems: const [],
        totalNetShoppingCostVnd: 0,
        totalGrossCostVnd: 0,
        savedByPantryVnd: 0,
        averageDailyCaloriesPerAdult: 0,
        distinctPantryIngredientsUsed: 0,
        holisticHighlights: holisticHighlights,
        relaxationNotices: const [
          'Không tìm thấy món nào đáp ứng toàn bộ bộ lọc nghiêm ngặt (dị ứng, nguyên liệu loại trừ, chế độ ăn và thiết bị bếp). Hãy thử thêm thiết bị hoặc nới lỏng bớt tùy chọn lọc.',
        ],
      );
    }

    final plannedDays = <PlannedDayMeals>[];
    final weeklyUsageCounts = <String, int>{};
    final totalSlots = daysToPlan.length * mealsToPlan.length;
    final generousBudgetLimit = profile.budgetVnd > 0 && totalSlots > 0
        ? ((profile.budgetVnd / totalSlots) * 1.6).round()
        : null;
    final profileVibes = profile.vibes.toSet();

    var usedStageB = false;
    var usedStageC = false;
    var usedStageD = false;

    for (var dayIdx = 0; dayIdx < daysToPlan.length; dayIdx++) {
      final dayOfWeek = daysToPlan[dayIdx];
      final previousDayIds = dayIdx > 0
          ? plannedDays[dayIdx - 1].meals.map((m) => m.recipe.id).toSet()
          : const <String>{};
      final sameDayIds = <String>{};
      final daySlots = <PlannedMealSlot>[];

      for (final mealType in mealsToPlan) {
        final slotPool =
            hardPool.where((r) => r.meals.contains(mealType)).toList();

        // Tầng A: Đúng buổi + đúng phong cách + trong trần ngân sách rộng + không trùng hôm qua/hôm nay.
        var candidates = slotPool.where((r) {
          if (sameDayIds.contains(r.id) || previousDayIds.contains(r.id)) {
            return false;
          }
          if (profileVibes.isNotEmpty && !r.vibes.any(profileVibes.contains)) {
            return false;
          }
          if (generousBudgetLimit != null &&
              r.netShoppingCostForProfile(profile) > generousBudgetLimit) {
            return false;
          }
          return true;
        }).toList();

        // Tầng B: Đúng buổi + không lặp ngày kề nhau, nới lỏng phong cách / ngân sách.
        if (candidates.isEmpty) {
          candidates = slotPool
              .where(
                (r) =>
                    !sameDayIds.contains(r.id) &&
                    !previousDayIds.contains(r.id),
              )
              .toList();
          if (candidates.isNotEmpty) usedStageB = true;
        }

        // Tầng C: Đúng buổi, cho phép lặp lại từ ngày trước khi kho món ít.
        if (candidates.isEmpty && slotPool.isNotEmpty) {
          final notSameDay =
              slotPool.where((r) => !sameDayIds.contains(r.id)).toList();
          candidates = notSameDay.isNotEmpty ? notSameDay : slotPool;
          usedStageC = true;
        }

        // Tầng D: Dự phòng chéo buổi trong hardPool để không bao giờ trống món.
        if (candidates.isEmpty) {
          final freshFallback = hardPool
              .where(
                (r) =>
                    !sameDayIds.contains(r.id) &&
                    !previousDayIds.contains(r.id),
              )
              .toList();
          if (freshFallback.isNotEmpty) {
            candidates = freshFallback;
          } else {
            final notSameDayFallback =
                hardPool.where((r) => !sameDayIds.contains(r.id)).toList();
            candidates =
                notSameDayFallback.isNotEmpty ? notSameDayFallback : hardPool;
          }
          usedStageD = true;
        }

        final chosen = _pickBestCandidate(
          candidates: candidates,
          profile: profile,
          mealType: mealType,
          previousDayRecipeIds: previousDayIds,
          sameDayRecipeIds: sameDayIds,
          weeklyUsageCounts: weeklyUsageCounts,
          holistic: holistic,
        );

        sameDayIds.add(chosen.recipe.id);
        weeklyUsageCounts[chosen.recipe.id] =
            (weeklyUsageCounts[chosen.recipe.id] ?? 0) + 1;

        daySlots.add(
          PlannedMealSlot(
            dayOfWeek: dayOfWeek,
            mealType: mealType,
            recipe: chosen.recipe,
            scaledGrossCostVnd: chosen.recipe.grossCostForProfile(profile),
            scaledNetCostVnd: chosen.recipe.netShoppingCostForProfile(profile),
            matchedPantryTags:
                chosen.recipe.matchedPantryTags(profile.pantryIngredients),
            holisticTags: holisticTagsFor(chosen.recipe, holistic),
            score: chosen.score,
          ),
        );
      }

      plannedDays.add(PlannedDayMeals(dayOfWeek: dayOfWeek, meals: daySlots));
    }

    final notices = <String>[
      if (usedStageB)
        'Một số bữa đã nới lỏng nhẹ tiêu chí phong cách hoặc trần chi phí/bữa để giữ thực đơn đa dạng và hợp chế độ ăn.',
      if (usedStageC)
        'Kho món phù hợp với bộ lọc hiện tại khá gọn nên một vài món được lặp lại giữa các ngày để đủ bữa.',
      if (usedStageD)
        'Chưa có đủ món chuyên biệt cho một buổi ăn trong bộ lọc hiện tại nên hệ thống đã linh hoạt dùng món từ buổi khác.',
    ];

    return _finalizePlan(
      profile: profile,
      days: plannedDays,
      baseNotices: notices,
      holisticHighlights: holisticHighlights,
    );
  }

  /// Danh sách món thay thế hợp lệ (qua [passesHardFilter]) cho ô bữa ăn cần đổi.
  static List<SmartRecipe> alternativesFor({
    required List<SmartRecipe> catalog,
    required GeneratedMealPlan currentPlan,
    required int dayOfWeek,
    required String mealType,
    int limit = 8,
    HolisticProfileSnapshot? holistic,
  }) {
    if (limit <= 0) return const [];

    final profile = currentPlan.profile;
    final dayIdx =
        currentPlan.days.indexWhere((d) => d.dayOfWeek == dayOfWeek);

    String? currentRecipeId;
    final previousDayIds = <String>{};
    final sameDayIds = <String>{};
    final weeklyUsageCounts = <String, int>{};

    for (var i = 0; i < currentPlan.days.length; i++) {
      final day = currentPlan.days[i];
      for (final slot in day.meals) {
        if (day.dayOfWeek == dayOfWeek && slot.mealType == mealType) {
          currentRecipeId = slot.recipe.id;
          continue;
        }
        weeklyUsageCounts[slot.recipe.id] =
            (weeklyUsageCounts[slot.recipe.id] ?? 0) + 1;
        if (day.dayOfWeek == dayOfWeek) {
          sameDayIds.add(slot.recipe.id);
        }
        if (dayIdx >= 0 && i == dayIdx - 1) {
          previousDayIds.add(slot.recipe.id);
        }
      }
    }

    final candidates = catalog
        .where((r) => r.id != currentRecipeId && passesHardFilter(r, profile))
        .toList();

    final scored = <({SmartRecipe recipe, bool matchesSlot, double score})>[
      for (final r in candidates)
        (
          recipe: r,
          matchesSlot: r.meals.contains(mealType),
          score: scoreRecipe(
            recipe: r,
            profile: profile,
            mealType: mealType,
            previousDayRecipeIds: previousDayIds,
            sameDayRecipeIds: sameDayIds,
            weeklyUsageCounts: weeklyUsageCounts,
            holistic: holistic,
          ),
        ),
    ];

    scored.sort((a, b) {
      if (a.matchesSlot != b.matchesSlot) {
        return a.matchesSlot ? -1 : 1;
      }
      final scoreCmp = b.score.compareTo(a.score);
      if (scoreCmp != 0) return scoreCmp;
      return a.recipe.id.compareTo(b.recipe.id);
    });

    return scored.take(limit).map((e) => e.recipe).toList();
  }

  /// Thay thế món ở một buổi cụ thể và tính lại toàn bộ danh sách đi chợ & chi phí.
  static GeneratedMealPlan replaceMeal({
    required GeneratedMealPlan plan,
    required int dayOfWeek,
    required String mealType,
    required SmartRecipe newRecipe,
    HolisticProfileSnapshot? holistic,
  }) {
    final profile = plan.profile;
    final dayIdx = plan.days.indexWhere((d) => d.dayOfWeek == dayOfWeek);

    final previousDayIds = dayIdx > 0
        ? plan.days[dayIdx - 1].meals.map((m) => m.recipe.id).toSet()
        : const <String>{};
    final sameDayIds = <String>{};
    final weeklyUsageCounts = <String, int>{};

    for (final day in plan.days) {
      for (final slot in day.meals) {
        if (day.dayOfWeek == dayOfWeek && slot.mealType == mealType) {
          continue;
        }
        weeklyUsageCounts[slot.recipe.id] =
            (weeklyUsageCounts[slot.recipe.id] ?? 0) + 1;
        if (day.dayOfWeek == dayOfWeek) {
          sameDayIds.add(slot.recipe.id);
        }
      }
    }

    final updatedSlot = PlannedMealSlot(
      dayOfWeek: dayOfWeek,
      mealType: mealType,
      recipe: newRecipe,
      scaledGrossCostVnd: newRecipe.grossCostForProfile(profile),
      scaledNetCostVnd: newRecipe.netShoppingCostForProfile(profile),
      matchedPantryTags: newRecipe.matchedPantryTags(profile.pantryIngredients),
      holisticTags: holisticTagsFor(newRecipe, holistic),
      score: scoreRecipe(
        recipe: newRecipe,
        profile: profile,
        mealType: mealType,
        previousDayRecipeIds: previousDayIds,
        sameDayRecipeIds: sameDayIds,
        weeklyUsageCounts: weeklyUsageCounts,
        holistic: holistic,
      ),
    );

    final updatedDays = <PlannedDayMeals>[];
    for (final day in plan.days) {
      if (day.dayOfWeek != dayOfWeek) {
        updatedDays.add(day);
        continue;
      }

      final meals = <PlannedMealSlot>[];
      var replaced = false;
      for (final slot in day.meals) {
        if (slot.mealType == mealType) {
          meals.add(updatedSlot);
          replaced = true;
        } else {
          meals.add(slot);
        }
      }
      if (!replaced) {
        meals.add(updatedSlot);
        meals.sort(
          (a, b) => _mealOrderIndex(a.mealType)
              .compareTo(_mealOrderIndex(b.mealType)),
        );
      }
      updatedDays.add(PlannedDayMeals(dayOfWeek: dayOfWeek, meals: meals));
    }

    final preservedNotices = plan.relaxationNotices
        .where((n) => !n.startsWith(_budgetNoticePrefix))
        .toList();

    return _finalizePlan(
      profile: profile,
      days: updatedDays,
      baseNotices: preservedNotices,
      holisticHighlights: plan.holisticHighlights,
    );
  }

  /// Cộng gộp nguyên liệu theo `tag + unit`, chia thành nhóm cần mua và có sẵn.
  static ({
    List<GroceryListItem> toBuy,
    List<GroceryListItem> inPantry,
    int netCostVnd,
    int grossCostVnd,
  }) buildGroceryLists({
    required List<PlannedDayMeals> days,
    required MealPlannerProfile profile,
  }) {
    final pantrySet = profile.pantryIngredients.toSet();
    final accumulators = <String, _GroceryAccumulator>{};

    var emptyIngredientNet = 0;
    var emptyIngredientGross = 0;

    for (final day in days) {
      for (final slot in day.meals) {
        final recipe = slot.recipe;
        if (recipe.ingredients.isEmpty) {
          emptyIngredientNet += slot.scaledNetCostVnd;
          emptyIngredientGross += slot.scaledGrossCostVnd;
          continue;
        }

        for (final ingredient in recipe.ingredients) {
          final normalizedTag = ingredient.tag;
          final normalizedUnit = ingredient.unit.trim();
          final key = '$normalizedTag|$normalizedUnit';
          final amount = ingredient.scaledAmount(profile.servingMultiplier);
          final grossCost = ingredient.scaledCostVnd(
            servingMultiplier: profile.servingMultiplier,
            priceMultiplier: profile.priceMultiplier,
          );
          final isInPantry = pantrySet.contains(normalizedTag);

          final acc = accumulators.putIfAbsent(
            key,
            () => _GroceryAccumulator(
              key: key,
              tag: normalizedTag,
              unit: normalizedUnit,
              inPantry: isInPantry,
            ),
          );
          acc.names.add(ingredient.name);
          acc.totalAmount += amount;
          acc.grossCostVnd += grossCost;
          if (!isInPantry) {
            acc.netCostVnd += grossCost;
          }
          acc.mealOccurrences += 1;
        }
      }
    }

    final toBuy = <GroceryListItem>[];
    final inPantry = <GroceryListItem>[];

    for (final acc in accumulators.values) {
      final displayName = acc.names.length == 1
          ? acc.names.first
          : ingredientTagLabel(acc.tag);
      final item = GroceryListItem(
        key: acc.key,
        name: displayName,
        tag: acc.tag,
        totalAmount: acc.totalAmount,
        unit: acc.unit,
        estimatedCostVnd: acc.netCostVnd,
        grossEstimatedCostVnd: acc.grossCostVnd,
        inPantry: acc.inPantry,
        mealOccurrences: acc.mealOccurrences,
      );
      if (acc.inPantry) {
        inPantry.add(item);
      } else {
        toBuy.add(item);
      }
    }

    toBuy.sort((a, b) {
      final costCmp = b.estimatedCostVnd.compareTo(a.estimatedCostVnd);
      return costCmp != 0 ? costCmp : a.name.compareTo(b.name);
    });
    inPantry.sort((a, b) {
      final costCmp =
          b.grossEstimatedCostVnd.compareTo(a.grossEstimatedCostVnd);
      return costCmp != 0 ? costCmp : a.name.compareTo(b.name);
    });

    final netCostVnd =
        toBuy.fold<int>(0, (s, item) => s + item.estimatedCostVnd) +
            emptyIngredientNet;
    final grossCostVnd =
        toBuy.fold<int>(0, (s, item) => s + item.grossEstimatedCostVnd) +
            inPantry.fold<int>(0, (s, item) => s + item.grossEstimatedCostVnd) +
            emptyIngredientGross;

    return (
      toBuy: toBuy,
      inPantry: inPantry,
      netCostVnd: netCostVnd,
      grossCostVnd: grossCostVnd,
    );
  }

  static GeneratedMealPlan _finalizePlan({
    required MealPlannerProfile profile,
    required List<PlannedDayMeals> days,
    required List<String> baseNotices,
    List<String> holisticHighlights = const [],
  }) {
    final grocery = buildGroceryLists(days: days, profile: profile);
    final totalCalories =
        days.fold<int>(0, (sum, d) => sum + d.dailyCaloriesPerAdult);
    final avgCalories =
        days.isEmpty ? 0 : (totalCalories / days.length).round();

    final usedPantryTags = <String>{
      for (final day in days)
        for (final slot in day.meals) ...slot.matchedPantryTags,
      for (final item in grocery.inPantry) item.tag,
    };

    final notices = List<String>.from(baseNotices);
    if (profile.budgetVnd > 0 && grocery.netCostVnd > profile.budgetVnd) {
      final over = grocery.netCostVnd - profile.budgetVnd;
      notices.add(
        '$_budgetNoticePrefix (${formatVnd(grocery.netCostVnd)}) đang vượt ngân sách mục tiêu (${formatVnd(profile.budgetVnd)}) khoảng ${formatVnd(over)}.',
      );
    }

    return GeneratedMealPlan(
      profile: profile,
      days: days,
      toBuyItems: grocery.toBuy,
      pantryUsedItems: grocery.inPantry,
      totalNetShoppingCostVnd: grocery.netCostVnd,
      totalGrossCostVnd: grocery.grossCostVnd,
      savedByPantryVnd: math.max(0, grocery.grossCostVnd - grocery.netCostVnd),
      averageDailyCaloriesPerAdult: avgCalories,
      distinctPantryIngredientsUsed: usedPantryTags.length,
      relaxationNotices: List<String>.unmodifiable(notices),
      holisticHighlights: List<String>.unmodifiable(holisticHighlights),
    );
  }

  static ({SmartRecipe recipe, double score}) _pickBestCandidate({
    required List<SmartRecipe> candidates,
    required MealPlannerProfile profile,
    required String mealType,
    required Set<String> previousDayRecipeIds,
    required Set<String> sameDayRecipeIds,
    required Map<String, int> weeklyUsageCounts,
    HolisticProfileSnapshot? holistic,
  }) {
    var bestRecipe = candidates.first;
    var bestScore = double.negativeInfinity;

    for (final candidate in candidates) {
      final score = scoreRecipe(
        recipe: candidate,
        profile: profile,
        mealType: mealType,
        previousDayRecipeIds: previousDayRecipeIds,
        sameDayRecipeIds: sameDayRecipeIds,
        weeklyUsageCounts: weeklyUsageCounts,
        holistic: holistic,
      );
      if (score > bestScore ||
          (score == bestScore && candidate.id.compareTo(bestRecipe.id) < 0)) {
        bestScore = score;
        bestRecipe = candidate;
      }
    }

    return (recipe: bestRecipe, score: bestScore);
  }

  static List<int> _normalizedDays(List<int> selectedDays) {
    final days = selectedDays.where((d) => d >= 1 && d <= 7).toSet().toList()
      ..sort();
    return days.isEmpty ? const [1, 2, 3, 4, 5, 6, 7] : days;
  }

  static List<String> _normalizedMeals(List<String> selectedMeals) {
    final selected = selectedMeals.toSet();
    final ordered = [
      for (final meal in _canonicalMealOrder)
        if (selected.contains(meal)) meal,
    ];
    return ordered.isEmpty ? const ['breakfast', 'lunch', 'dinner'] : ordered;
  }

  static int _mealOrderIndex(String mealType) {
    final idx = _canonicalMealOrder.indexOf(mealType);
    return idx < 0 ? _canonicalMealOrder.length : idx;
  }

  static double _targetCaloriesForMeal(
    MealPlannerProfile profile,
    String mealType,
  ) {
    final meals = _normalizedMeals(profile.selectedMeals);
    var totalWeight = 0.0;
    for (final m in meals) {
      totalWeight += _mealCalorieWeights[m] ?? 0.25;
    }
    if (totalWeight <= 0) totalWeight = 1.0;
    final mealWeight = _mealCalorieWeights[mealType] ?? 0.25;
    return profile.dailyCalorieTarget * (mealWeight / totalWeight);
  }
}

class _GroceryAccumulator {
  final String key;
  final String tag;
  final String unit;
  final bool inPantry;
  final Set<String> names = <String>{};
  double totalAmount = 0.0;
  int netCostVnd = 0;
  int grossCostVnd = 0;
  int mealOccurrences = 0;

  _GroceryAccumulator({
    required this.key,
    required this.tag,
    required this.unit,
    required this.inPantry,
  });
}
