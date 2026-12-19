import 'package:flutter/material.dart';

import '../../../data/nutrition_repository.dart';
import '../../../theme/app_theme.dart';
import '../screens/meal_plan_result_screen.dart';
import '../screens/meal_planner_wizard_screen.dart';

class SmartMealPlannerPromoCard extends StatelessWidget {
  const SmartMealPlannerPromoCard({super.key, required this.nutrition});

  final NutritionRepository nutrition;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: nutrition,
    builder: (context, _) {
      final profile = nutrition.mealPlannerProfile;
      return Card(
        key: const ValueKey('smart_meal_planner_promo_card'),
        margin: const EdgeInsets.only(bottom: 14),
        clipBehavior: Clip.antiAlias,
        color: AppTheme.primaryDark,
        child: InkWell(
          key: const ValueKey('smart_meal_planner_cta'),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => profile == null
                  ? const MealPlannerWizardScreen()
                  : MealPlanResultScreen(initialProfile: profile),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                const CircleAvatar(
                  radius: 26,
                  backgroundImage: AssetImage(
                    'assets/images/food/meal_lunch.jpg',
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Thực đơn thông minh',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                          fontSize: 16,
                        ),
                      ),
                      Text(
                        profile == null
                            ? 'Lên kế hoạch trong 8 bước'
                            : 'Xem thực đơn và đi chợ',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right_rounded, color: Colors.white),
              ],
            ),
          ),
        ),
      );
    },
  );
}
