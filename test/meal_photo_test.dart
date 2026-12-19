import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:healthcare/data/nutrition_repository.dart';
import 'package:healthcare/data/vietnam_food_source.dart';
import 'package:healthcare/models/nutrition.dart';
import 'package:healthcare/services/meal_photo_library.dart';
import 'package:healthcare/screens/meal_photo_screen.dart';
import 'package:healthcare/features/meal_planner/screens/meal_planner_wizard_screen.dart';

const dish = CatalogFood(
  id: 'rice',
  name: 'Cơm gà',
  category: FoodCategory.vietnamese,
  calories: 400,
  protein: 20,
  carbs: 50,
  fat: 12,
  servingLabel: '1 phần',
  ingredients: [
    'Cơm trắng (100g)',
    'Ức gà (120g)',
    'Cà chua (15g)',
    'Thịt bò chay (10g)',
  ],
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'Vietnamese search and ingredient suggestions distinguish cà chua from cá',
    () {
      expect(photoFoodChoices([dish], 'com ga').single, dish);
      expect(pantrySuggestions(dish), {'rice', 'chicken', 'tomato'});
    },
  );
  test(
    'Photo journal keeps portions, user isolation and local photo path',
    () async {
      final repo = NutritionRepository();
      final now = DateTime.now();
      final entry = await repo.addFood(
        userId: 'A',
        food: dish,
        slot: MealSlot.lunch,
        portion: .5,
        calorieGoal: 2000,
        photoPath: 'assets/images/food/meal_lunch.jpg',
      );
      expect(repo.todayEntries.single.calories, 200);
      expect(repo.todayEntries.single.photoPath, entry.photoPath);
      expect(entry.toCloudMap(), isNot(contains('photo_path')));
      expect(await repo.entriesInRange('B', now, now), isEmpty);
      expect(await MealPhotoLibrary.similar(entry.photoPath!, [entry, entry]), [
        'rice',
      ]);
      expect(await MealPhotoLibrary.similar('missing.jpg', [entry]), isEmpty);
    },
  );
  testWidgets(
    'Photo screen can open a previous meal without logging a duplicate',
    (tester) async {
      final repo = NutritionRepository();
      await repo.addFood(
        userId: 'A',
        food: dish,
        slot: MealSlot.lunch,
        calorieGoal: 2000,
        photoPath: 'assets/images/food/meal_lunch.jpg',
      );
      await tester.pumpWidget(
        MaterialApp(
          home: MealPhotoScreen(nutrition: repo, userId: 'A'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Chọn ảnh'), findsOneWidget);
      await tester.tap(find.text('Cơm gà'));
      await tester.pumpAndSettle();
      expect(find.text('Từ nhật ký'), findsOneWidget);
      expect(repo.todayEntries, hasLength(1));
    },
  );
  testWidgets('Suggested pantry items require explicit confirmation', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: MealPlannerWizardScreen(
          initialStep: 6,
          sourceDish: 'Cơm gà',
          suggestedPantry: {'chicken'},
        ),
      ),
    );
    await tester.pumpAndSettle();
    final chip = find.byKey(const ValueKey('suggested_chicken'));
    expect(tester.widget<FilterChip>(chip).selected, isFalse);
    await tester.tap(chip);
    await tester.pumpAndSettle();
    expect(tester.widget<FilterChip>(chip).selected, isTrue);
    expect(find.text('1 đã chọn'), findsOneWidget);
  });
}
