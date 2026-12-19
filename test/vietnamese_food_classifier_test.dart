import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_mlkit_image_labeling/google_mlkit_image_labeling.dart';
import 'package:healthcare/data/vietnam_food_source.dart';
import 'package:healthcare/screens/meal_photo_screen.dart';
import 'package:healthcare/services/meal_photo_library.dart';
import 'package:healthcare/services/vietnamese_food_classifier.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final names = File('assets/models/vn_dishes.txt').readAsLinesSync();
  ImageLabel label(int i, double p) =>
      ImageLabel(index: i, confidence: p, label: 'ignored');
  test(
    'Mobile model header, size and vocabulary match the local catalog',
    () async {
      final file = File('assets/models/vn_food_lite0_v1.tflite');
      expect(file.lengthSync(), VietnameseFoodClassifier.modelBytes);
      expect(
        String.fromCharCodes(file.readAsBytesSync().sublist(4, 8)),
        'TFL3',
      );
      expect(names.toSet(), hasLength(30));
      final catalog = await VietnamFoodSource().load();
      for (final name in names) {
        expect(
          photoFoodChoices(catalog, DishCandidate(name, 1).searchTerm),
          isNotEmpty,
          reason: name,
        );
      }
    },
  );
  test('Scores use class indices, ignore malformed labels and keep three distinct dishes', () {
    final picks = VietnameseFoodClassifier.rank([
      label(30, 1),
      label(-1, 1),
      label(1, double.nan),
      label(3, .01),
      label(28, .62),
      label(28, .1),
      label(23, .22),
      label(14, .15),
    ], names);
    expect(picks.map((e) => e.name), ['Phở', 'Cơm tấm', 'Bún bò Huế']);
    expect(VietnameseFoodClassifier.hasClearLead(picks), isTrue);
    expect(VietnameseFoodClassifier.hasClearLead([]), isFalse);
  });
  testWidgets(
    'Uncertain prediction lets the user choose another dish on a phone',
    (tester) async {
      final picks = VietnameseFoodClassifier.rank([
        label(15, .41),
        label(18, .33),
        label(12, .24),
      ], names);
      DishCandidate? choice;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 280,
              child: DishSuggestions(
                candidates: picks,
                selected: '',
                onSelected: (c) => choice = c,
              ),
            ),
          ),
        ),
      );
      expect(find.textContaining('chưa chắc chắn'), findsOneWidget);
      expect(choice, isNull);
      await tester.tap(find.text('Bún thịt nướng'));
      expect(choice, picks[1]);
      expect(tester.takeException(), isNull);
    },
  );
}
