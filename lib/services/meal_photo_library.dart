import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../data/vietnam_food_source.dart';
import '../features/meal_planner/models/meal_planner_constants.dart';
import '../models/nutrition.dart';

class MealPhotoLibrary {
  static const folder = 'meal_photos';

  static Future<String> persist(String source) async {
    final docs = await getApplicationDocumentsDirectory();
    final dir = Directory(p.join(docs.path, folder));
    await dir.create(recursive: true);
    final ext = p.extension(source).toLowerCase();
    final name =
        '${DateTime.now().microsecondsSinceEpoch}${RegExp(r"^\.[a-z0-9]{2,5}$").hasMatch(ext) ? ext : ".jpg"}';
    return (await File(source).copy(p.join(dir.path, name))).path;
  }

  static Future<void> discard(String? path) async {
    if (path == null) return;
    try {
      final docs = await getApplicationDocumentsDirectory();
      if (p.equals(p.dirname(path), p.join(docs.path, folder))) {
        await File(path).delete();
      }
    } catch (_) {
      // The original may already be missing.
    }
  }

  // Compare downscaled RGB grids, never upload files or assign a dish automatically.
  static Future<Uint8List?> _grid(String path) async {
    try {
      final file = File(path);
      if (await file.length() > 24 * 1024 * 1024) return null;
      final codec = await ui.instantiateImageCodec(
        await file.readAsBytes(),
        targetWidth: 12,
        targetHeight: 12,
      );
      try {
        final frame = await codec.getNextFrame();
        try {
          final data = await frame.image.toByteData();
          return data?.buffer.asUint8List();
        } finally {
          frame.image.dispose();
        }
      } finally {
        codec.dispose();
      }
    } catch (_) {
      return null;
    }
  }

  static Future<List<String>> similar(
    String source,
    Iterable<MealEntry> history,
  ) async {
    final entries = history.where((e) => e.photoPath != null).take(12);
    if (entries.isEmpty) return [];
    final query = await _grid(source);
    if (query == null) return [];
    final scores = <String, double>{};
    for (final entry in entries) {
      final other = await _grid(entry.photoPath!);
      if (other == null || other.length != query.length) continue;
      var delta = 0;
      for (var i = 0; i < query.length; i++) {
        if (i % 4 != 3) delta += (query[i] - other[i]).abs();
      }
      final distance = delta / (12 * 12 * 3);
      if (distance < 32 &&
          distance < (scores[entry.foodId] ?? double.infinity)) {
        scores[entry.foodId] = distance;
      }
    }
    final ids = scores.keys.toList()
      ..sort((a, b) => scores[a]!.compareTo(scores[b]!));
    return ids.take(3).toList();
  }
}

String _words(String text) =>
    foldVietnamese(text).replaceAll(RegExp('[^a-z0-9]+'), ' ').trim();

List<FoodItem> photoFoodChoices(Iterable<FoodItem> foods, String query) {
  final q = _words(query);
  if (q.isEmpty) return [];
  final matches = <({FoodItem food, int rank})>[];
  for (final food in foods) {
    final name = _words(food.name);
    if (!(' $name ').contains(' $q ') && !name.startsWith(q)) continue;
    final rank = name == q
        ? 0
        : name.startsWith('$q ')
        ? 1
        : 2;
    matches.add((food: food, rank: rank));
  }
  matches.sort((a, b) {
    final rank = a.rank.compareTo(b.rank);
    if (rank != 0) return rank;
    final vegA = a.food is CatalogFood && (a.food as CatalogFood).vegetarian;
    final vegB = b.food is CatalogFood && (b.food as CatalogFood).vegetarian;
    if (vegA != vegB) return vegA ? 1 : -1;
    return a.food.name.length.compareTo(b.food.name.length);
  });
  return matches.map((e) => e.food).toList();
}

// Catalog ingredients are recipe suggestions, not an assertion of stock.
Set<String> pantrySuggestions(FoodItem food) {
  final ingredients = food is CatalogFood && food.ingredients.isNotEmpty
      ? food.ingredients
      : [food.name];
  const aliases = {
    'chicken': ['ức gà', 'đùi gà', 'thịt gà'],
    'pork': ['thịt lợn', 'sườn heo', 'thịt nạc'],
    'beef': ['bắp bò', 'bò viên'],
    'tofu': ['đậu phụ'],
    'rice': ['cơm trắng', 'gạo tẻ'],
    'spinach': ['cải bó xôi'],
    'cucumber': ['dưa chuột'],
    'broccoli': ['súp lơ xanh'],
    'scallion': ['hành hoa'],
    'peanut': ['lạc rang'],
    'sesame': ['vừng'],
  };
  final result = <String>{};
  for (final ingredient in ingredients) {
    final text = ' ${_words(ingredient.split('(').first)} ';
    for (final option in kPantryIngredientOptions) {
      final terms = [
        option.label.split(' / ').first.split(' (').first,
        ...?aliases[option.id],
      ];
      if (terms.any((term) => text.contains(' ${_words(term)} '))) {
        if (text.contains(' chay ') &&
            const {
              'chicken',
              'pork',
              'beef',
              'fish',
              'shrimp',
            }.contains(option.id)) {
          continue;
        }
        if (option.id == 'fish' &&
            !ingredient.toLowerCase().trim().startsWith('cá ')) {
          continue;
        }
        result.add(option.id);
      }
    }
  }
  return result;
}
