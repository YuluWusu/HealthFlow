import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:healthcare/data/app_scope.dart';
import 'package:healthcare/data/health_repository.dart';
import 'package:healthcare/data/nutrition_repository.dart';
import 'package:healthcare/data/nutrition_store.dart';
import 'package:healthcare/data/workout_repository.dart';
import 'package:healthcare/data/workout_store.dart';
import 'package:healthcare/models/health_metric.dart';
import 'package:healthcare/models/nutrition.dart';
import 'package:healthcare/models/workout.dart';
import 'package:healthcare/widgets/correlation_view.dart';

void main() {
  testWidgets('Ba biểu đồ ghép theo ngày, không ghép theo thứ tự nhập', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 2100);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final health = HealthRepository();
    final meals = InMemoryNutritionStore();
    final logs = InMemoryWorkoutStore();
    final workout = WorkoutRepository(store: logs);
    final now = DateTime.now();
    for (int i = 1; i <= 8; i++) {
      final date = DateTime(now.year, now.month, now.day - i, 7);
      for (final (type, value) in [
        (HealthMetricType.sleep, 6 + i / 4),
        (HealthMetricType.heartRate, 80.0 - i),
        (HealthMetricType.weight, 60 + i / 10),
      ]) {
        await health.addMetric(
          HealthMetric(
            id: '${type.name}-$i',
            userId: 'u',
            type: type,
            value: value,
            recordedAt: date,
          ),
        );
      }
      if (i == 2) continue;
      await logs.insertLog(
        WorkoutLog(
          id: 'log-$i',
          userId: 'u',
          workoutId: 'w',
          workoutName: 'Tập',
          minutes: 10 + i,
          caloriesBurned: 35,
          completedAt: date.add(const Duration(hours: 9)),
        ),
      );
      await meals.insertEntry(
        MealEntry(
          id: 'entry-$i',
          userId: 'u',
          foodId: 'f',
          foodName: 'Cơm',
          slot: MealSlot.lunch,
          portion: 1,
          calories: 300 + i * 10,
          protein: 0,
          carbs: 0,
          fat: 0,
          eatenAt: date.add(const Duration(hours: 5)),
        ),
      );
    }
    await workout.loadDay('u');
    await tester.pumpWidget(
      AppScope(
        data: AppData(
          health: health,
          workout: workout,
          nutrition: NutritionRepository(store: meals),
        ),
        child: MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => showCorrelations(context, 'u'),
                child: const Text('Mở'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Mở'));
    await tester.pumpAndSettle();
    expect(find.text('8 ngày có đủ dữ liệu'), findsOneWidget);
    expect(find.text('7 ngày có đủ dữ liệu'), findsNWidgets(2));
    expect(find.textContaining('r = -1.00'), findsOneWidget);
    expect(find.textContaining('r = 1.00'), findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });
}
