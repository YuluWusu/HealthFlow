import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

import '../models/smart_recipe.dart';

/// Đọc và lưu cache bộ công thức nấu ăn cho Smart Meal Planner.
class SmartRecipeSource {
  static const String assetPath = 'assets/data/smart_recipes.json';

  static final SmartRecipeSource instance = SmartRecipeSource();

  List<SmartRecipe>? _cache;

  Future<List<SmartRecipe>> load({bool forceReload = false}) async {
    final cached = _cache;
    if (!forceReload && cached != null) return cached;
    final raw = await rootBundle.loadString(assetPath);
    return _cache = parseJsonString(raw);
  }

  /// Giải mã trực tiếp chuỗi JSON thành danh sách [SmartRecipe] (dùng được
  /// trong unit test không phụ thuộc `rootBundle`).
  static List<SmartRecipe> parseJsonString(String rawJson) {
    final decoded = jsonDecode(rawJson);
    final List<dynamic> list;
    if (decoded is List<dynamic>) {
      list = decoded;
    } else if (decoded is Map<String, dynamic> && decoded['recipes'] is List) {
      list = decoded['recipes'] as List<dynamic>;
    } else {
      throw const FormatException(
        'Dữ liệu công thức phải là mảng JSON hợp lệ.',
      );
    }

    return List<SmartRecipe>.unmodifiable(
      list.map((e) => SmartRecipe.fromJson(e as Map<String, dynamic>)),
    );
  }
}
